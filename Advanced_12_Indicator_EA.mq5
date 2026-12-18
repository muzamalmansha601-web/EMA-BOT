
#property strict
#include <Trade/Trade.mqh>

CTrade trade;

// ===== SETTINGS =====
input double LotSize = 0.01;
input int FastEMA = 20;
input int SlowEMA = 50;
input int SignalCount = 9;
input ENUM_TIMEFRAMES TF = PERIOD_M15;
input ulong Magic = 205012;
input double SL_ATR = 2.0;
input double TP_ATR = 3.0;

int hEMA1,hEMA2,hRSI,hMACD,hADX;
int hStoch,hBands,hCCI,hWPR,hSAR,hIchi;
int hMomentum,hMFI,hATR;

datetime lastBar=0;

// ===== INITIALIZE =====
int OnInit()
{
   trade.SetExpertMagicNumber(Magic);
   trade.SetTypeFillingBySymbol(_Symbol);

   hEMA1=iMA(_Symbol,TF,FastEMA,0,MODE_EMA,PRICE_CLOSE);
   hEMA2=iMA(_Symbol,TF,SlowEMA,0,MODE_EMA,PRICE_CLOSE);
   hRSI=iRSI(_Symbol,TF,14,PRICE_CLOSE);
   hMACD=iMACD(_Symbol,TF,12,26,9,PRICE_CLOSE);
   hADX=iADX(_Symbol,TF,14);

   hStoch=iStochastic(_Symbol,TF,5,3,3,MODE_SMA,STO_LOWHIGH);
   hBands=iBands(_Symbol,TF,20,0,2.0,PRICE_CLOSE);
   hCCI=iCCI(_Symbol,TF,14,PRICE_TYPICAL);
   hWPR=iWPR(_Symbol,TF,14);
   hSAR=iSAR(_Symbol,TF,0.02,0.2);
   hIchi=iIchimoku(_Symbol,TF,9,26,52);

   hMomentum=iMomentum(_Symbol,TF,14,PRICE_CLOSE);
   hMFI=iMFI(_Symbol,TF,14,VOLUME_TICK);
   hATR=iATR(_Symbol,TF,14);

   int handles[]={
      hEMA1,hEMA2,hRSI,hMACD,hADX,hStoch,
      hBands,hCCI,hWPR,hSAR,hIchi,
      hMomentum,hMFI,hATR
   };

   for(int i=0;i<ArraySize(handles);i++)
      if(handles[i]==INVALID_HANDLE)
         return INIT_FAILED;

   return INIT_SUCCEEDED;
}

// ===== RELEASE =====
void OnDeinit(const int reason)
{
   IndicatorRelease(hEMA1);
   IndicatorRelease(hEMA2);
   IndicatorRelease(hRSI);
   IndicatorRelease(hMACD);
   IndicatorRelease(hADX);
   IndicatorRelease(hStoch);
   IndicatorRelease(hBands);
   IndicatorRelease(hCCI);
   IndicatorRelease(hWPR);
   IndicatorRelease(hSAR);
   IndicatorRelease(hIchi);
   IndicatorRelease(hMomentum);
   IndicatorRelease(hMFI);
   IndicatorRelease(hATR);
}

// ===== GET INDICATOR =====
bool GetVal(int handle,int buffer,double &value)
{
   double data[];
   ArraySetAsSeries(data,true);

   if(CopyBuffer(handle,buffer,1,1,data)!=1)
      return false;

   value=data[0];
   return MathIsValidNumber(value);
}

// ===== MAIN TRADING =====
void OnTick()
{
   datetime bar=iTime(_Symbol,TF,0);

   if(bar==0 || bar==lastBar)
      return;

   lastBar=bar;

   double c=iClose(_Symbol,TF,1);

   double e20,e50,rsi,macd,macdSig;
   double adx,plusDI,minusDI,k,d;
   double middle,cci,wpr,sar,tenkan,kijun;
   double mom,mfi,atr;

   if(!GetVal(hEMA1,0,e20) ||
      !GetVal(hEMA2,0,e50) ||
      !GetVal(hRSI,0,rsi) ||
      !GetVal(hMACD,0,macd) ||
      !GetVal(hMACD,1,macdSig) ||
      !GetVal(hADX,0,adx) ||
      !GetVal(hADX,1,plusDI) ||
      !GetVal(hADX,2,minusDI) ||
      !GetVal(hStoch,0,k) ||
      !GetVal(hStoch,1,d) ||
      !GetVal(hBands,0,middle) ||
      !GetVal(hCCI,0,cci) ||
      !GetVal(hWPR,0,wpr) ||
      !GetVal(hSAR,0,sar) ||
      !GetVal(hIchi,0,tenkan) ||
      !GetVal(hIchi,1,kijun) ||
      !GetVal(hMomentum,0,mom) ||
      !GetVal(hMFI,0,mfi) ||
      !GetVal(hATR,0,atr))
      return;

   if(atr<=0 || c<=0)
      return;

   int buy=0;
   int sell=0;

   // 1 EMA 20/50
   if(e20>e50) buy++;
   else if(e20<e50) sell++;

   // 2 RSI
   if(rsi>50) buy++;
   else if(rsi<50) sell++;

   // 3 MACD
   if(macd>macdSig) buy++;
   else if(macd<macdSig) sell++;

   // 4 ADX
   if(adx>=20)
   {
      if(plusDI>minusDI) buy++;
      else if(minusDI>plusDI) sell++;
   }

   // 5 Stochastic
   if(k>d) buy++;
   else if(k<d) sell++;

   // 6 Bollinger Bands
   if(c>middle) buy++;
   else if(c<middle) sell++;

   // 7 CCI
   if(cci>0) buy++;
   else if(cci<0) sell++;

   // 8 Williams %R
   if(wpr>-50) buy++;
   else if(wpr<-50) sell++;

   // 9 Parabolic SAR
   if(c>sar) buy++;
   else if(c<sar) sell++;

   // 10 Ichimoku
   if(tenkan>kijun) buy++;
   else if(tenkan<kijun) sell++;

   // 11 Momentum
   if(mom>100) buy++;
   else if(mom<100) sell++;

   // 12 MFI
   if(mfi>50) buy++;
   else if(mfi<50) sell++;

   bool buySignal=(buy>=SignalCount && buy>sell);
   bool sellSignal=(sell>=SignalCount && sell>buy);

   if(!buySignal && !sellSignal)
      return;

   // Existing position check
   if(PositionSelect(_Symbol))
   {
      ulong pm=(ulong)PositionGetInteger(POSITION_MAGIC);

      if(pm!=Magic)
         return;

      ENUM_POSITION_TYPE type=
         (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

      if(buySignal && type==POSITION_TYPE_BUY)
         return;

      if(sellSignal && type==POSITION_TYPE_SELL)
         return;

      if(!trade.PositionClose(_Symbol))
      {
         Print("Close failed: ",
               trade.ResultRetcodeDescription());
         return;
      }
   }

   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);

   if(buySignal)
   {
      double sl=NormalizeDouble(ask-SL_ATR*atr,_Digits);
      double tp=NormalizeDouble(ask+TP_ATR*atr,_Digits);

      if(!trade.Buy(LotSize,_Symbol,0,sl,tp,"12 Indicator BUY"))
         Print("BUY failed: ",trade.ResultRetcodeDescription());
   }

   if(sellSignal)
   {
      double sl=NormalizeDouble(bid+SL_ATR*atr,_Digits);
      double tp=NormalizeDouble(bid-TP_ATR*atr,_Digits);

      if(!trade.Sell(LotSize,_Symbol,0,sl,tp,"12 Indicator SELL"))
         Print("SELL failed: ",trade.ResultRetcodeDescription());
   }
}
