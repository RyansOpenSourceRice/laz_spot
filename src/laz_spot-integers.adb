package body Laz_Spot.Integers
  with SPARK_Mode => On
is
   function Wrap_S32 (V : Integer_64) return Integer_32 is
      W : Integer_64 := V;
   begin
      if W > Integer_64 (Integer_32'Last) then
         W := W - 2 ** 32;
      elsif W < Integer_64 (Integer_32'First) then
         W := W + 2 ** 32;
      end if;
      return Integer_32 (W);
   end Wrap_S32;

   function IDiff32 (Pred, Value : Integer_32) return Integer_32 is
   begin
      return Wrap_S32 (Integer_64 (Value) - Integer_64 (Pred));
   end IDiff32;

   function ISum32 (Pred, C : Integer_32) return Integer_32 is
   begin
      return Wrap_S32 (Integer_64 (Pred) + Integer_64 (C));
   end ISum32;

   function IDiff16 (Pred, Value : Unsigned_16) return Integer_32 is
      C : constant Integer_32 :=
        IDiff32 (Integer_32 (Pred), Integer_32 (Value));
   begin
      if C < -32_768 then
         return C + 65_536;
      elsif C > 32_767 then
         return C - 65_536;
      end if;
      return C;
   end IDiff16;

   function ISum16 (Pred : Unsigned_16; C : Integer_32)
     return Unsigned_16
   is
      V : Integer_32 := ISum32 (Integer_32 (Pred), C);
   begin
      if V < 0 then
         V := V + 65_536;
      elsif V >= 65_536 then
         V := V - 65_536;
      end if;
      return Unsigned_16 (V);
   end ISum16;

   function IDiff8 (Pred, Value : Unsigned_8) return Integer_32 is
      C : constant Integer_32 :=
        IDiff32 (Integer_32 (Pred), Integer_32 (Value));
   begin
      if C < -128 then
         return C + 256;
      elsif C > 127 then
         return C - 256;
      end if;
      return C;
   end IDiff8;

   function ISum8 (Pred : Unsigned_8; C : Integer_32) return Unsigned_8 is
      V : Integer_32 := ISum32 (Integer_32 (Pred), C);
   begin
      if V < 0 then
         V := V + 256;
      elsif V >= 256 then
         V := V - 256;
      end if;
      return Unsigned_8 (V);
   end ISum8;

   function Find_K (C : Integer_32) return Natural is
   begin
      if C = 0 or C = 1 then
         return 0;
      end if;
      if C = Integer_32'First then
         return 32;
      end if;
      for K in 1 .. 31 loop
         if (C > 0 and then Integer_64 (C) <= Integer_64 (2 ** K))
           or else
            (C < 0
             and then -Integer_64 (C) <= Integer_64 (2 ** K) - 1)
         then
            return K;
         end if;
      end loop;
      return 32;
   end Find_K;

   procedure Init_Bank (B : out Corrector_Bank) is
   begin
      Init_Bits (B.Bits);
      Init_Symbols (B.C002, 2);
      Init_Symbols (B.C004, 4);
      Init_Symbols (B.C008, 8);
      Init_Symbols (B.C016, 16);
      Init_Symbols (B.C032, 32);
      Init_Symbols (B.C064, 64);
      Init_Symbols (B.C128, 128);
      for K in Large_Correctors'Range loop
         Init_Symbols (B.C256 (K), 256);
      end loop;
   end Init_Bank;

   procedure Init_Instance (I : out Integer_Instance; Bits : Width_Bits) is
   begin
      I.Bits := Bits;
      Init_Symbols (I.K, Bits + 1);
   end Init_Instance;

   procedure Encode_Corrector
     (Bank : in out Corrector_Bank; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      K : Natural; Sym : Natural; Ok : in out Boolean)
   is
   begin
      case K is
         when 1 =>
            Encode_Symbol (Bank.C002, S, Buf, Pos, Sym, Ok);
         when 2 =>
            Encode_Symbol (Bank.C004, S, Buf, Pos, Sym, Ok);
         when 3 =>
            Encode_Symbol (Bank.C008, S, Buf, Pos, Sym, Ok);
         when 4 =>
            Encode_Symbol (Bank.C016, S, Buf, Pos, Sym, Ok);
         when 5 =>
            Encode_Symbol (Bank.C032, S, Buf, Pos, Sym, Ok);
         when 6 =>
            Encode_Symbol (Bank.C064, S, Buf, Pos, Sym, Ok);
         when 7 =>
            Encode_Symbol (Bank.C128, S, Buf, Pos, Sym, Ok);
         when 8 .. Max_Corrector =>
            Encode_Symbol (Bank.C256 (K), S, Buf, Pos, Sym, Ok);
         when others =>
            Ok := False;
      end case;
   end Encode_Corrector;

   procedure Decode_Corrector
     (Bank : in out Corrector_Bank; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      K : Natural; Sym : out Natural; Ok : in out Boolean)
   is
   begin
      Sym := 0;
      case K is
         when 1 =>
            Decode_Symbol (Bank.C002, S, Buf, Pos, Sym, Ok);
         when 2 =>
            Decode_Symbol (Bank.C004, S, Buf, Pos, Sym, Ok);
         when 3 =>
            Decode_Symbol (Bank.C008, S, Buf, Pos, Sym, Ok);
         when 4 =>
            Decode_Symbol (Bank.C016, S, Buf, Pos, Sym, Ok);
         when 5 =>
            Decode_Symbol (Bank.C032, S, Buf, Pos, Sym, Ok);
         when 6 =>
            Decode_Symbol (Bank.C064, S, Buf, Pos, Sym, Ok);
         when 7 =>
            Decode_Symbol (Bank.C128, S, Buf, Pos, Sym, Ok);
         when 8 .. Max_Corrector =>
            Decode_Symbol (Bank.C256 (K), S, Buf, Pos, Sym, Ok);
         when others =>
            Ok := False;
      end case;
   end Decode_Corrector;

   procedure Encode_Diff
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : Integer_32; K_Used : out Natural; Ok : in out Boolean)
   is
      K      : constant Natural := Find_K (C_Value);
      Mapped : Integer_64;
      High   : Integer_64;
   begin
      K_Used := K;
      Encode_Symbol (Inst.K, S, Buf, Pos, K, Ok);
      if not Ok then
         return;
      end if;
      if K = 0 then
         Encode_Bit (Bank.Bits, S, Buf, Pos, C_Value = 1, Ok);
      elsif K = 32 then
         null;
      else
         if C_Value < 0 then
            Mapped := Integer_64 (C_Value) + Integer_64 (2 ** K) - 1;
         else
            Mapped := Integer_64 (C_Value) - 1;
         end if;
         if K <= 8 then
            Encode_Corrector
              (Bank, S, Buf, Pos, K, Natural (Mapped), Ok);
         else
            High := Mapped / Integer_64 (2 ** (K - 8));
            Encode_Corrector
              (Bank, S, Buf, Pos, K, Natural (High), Ok);
            if Ok then
               Write_Bits
                 (S, Buf, Pos, K - 8,
                  Unsigned_64
                    (Mapped mod Integer_64 (2 ** (K - 8))), Ok);
            end if;
         end if;
      end if;
   end Encode_Diff;

   procedure Decode_Diff
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : out Integer_32; K_Used : out Natural;
      Ok : in out Boolean)
   is
      K      : Natural := 0;
      Bit    : Boolean := False;
      Corr   : Natural := 0;
      Low    : Unsigned_64 := 0;
      Mapped : Integer_64 := 0;
   begin
      C_Value := 0;
      K_Used := 0;
      Decode_Symbol (Inst.K, S, Buf, Pos, K, Ok);
      if not Ok then
         return;
      end if;
      K_Used := K;
      if K = 0 then
         Decode_Bit (Bank.Bits, S, Buf, Pos, Bit, Ok);
         if Ok then
            C_Value := (if Bit then 1 else 0);
         end if;
      elsif K = 32 then
         C_Value := Integer_32'First;
      elsif K <= 31 then
         Decode_Corrector (Bank, S, Buf, Pos, K, Corr, Ok);
         if not Ok then
            return;
         end if;
         if K <= 8 then
            Mapped := Integer_64 (Corr);
         else
            Read_Bits (S, Buf, Pos, K - 8, Low, Ok);
            if not Ok then
               return;
            end if;
            Mapped :=
              Integer_64 (Corr) * Integer_64 (2 ** (K - 8))
              + Integer_64 (Low);
         end if;
         if Mapped >= Integer_64 (Integer_32'Last) then
            Ok := False;
            return;
         end if;
         if Mapped >= Integer_64 (2 ** (K - 1)) then
            C_Value := Integer_32 (Mapped + 1);
         else
            C_Value := Integer_32 (Mapped - (Integer_64 (2 ** K) - 1));
         end if;
      else
         Ok := False;
      end if;
    end Decode_Diff;

   procedure Encode_I32
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Integer_32; Ok : in out Boolean)
   is
      Dummy : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      Encode_Diff (Bank, Inst, S, Buf, Pos, IDiff32 (Pred, Value), Dummy, Ok);
   end Encode_I32;

   procedure Decode_I32
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Integer_32; Value : out Integer_32; Ok : in out Boolean)
   is
      Diff  : Integer_32 := 0;
      Dummy : Natural := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_Diff (Bank, Inst, S, Buf, Pos, Diff, Dummy, Ok);
      if Ok then
         Value := ISum32 (Pred, Diff);
      end if;
   end Decode_I32;

   procedure Encode_I16
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_16; Ok : in out Boolean)
   is
      Dummy : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      Encode_Diff (Bank, Inst, S, Buf, Pos, IDiff16 (Pred, Value), Dummy, Ok);
   end Encode_I16;

   procedure Decode_I16
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_16; Value : out Unsigned_16; Ok : in out Boolean)
   is
      Diff  : Integer_32 := 0;
      Dummy : Natural := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_Diff (Bank, Inst, S, Buf, Pos, Diff, Dummy, Ok);
      if Ok then
         Value := ISum16 (Pred, Diff);
      end if;
   end Decode_I16;

   procedure Encode_I8
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_8; Ok : in out Boolean)
   is
      Dummy : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      Encode_Diff (Bank, Inst, S, Buf, Pos, IDiff8 (Pred, Value), Dummy, Ok);
   end Encode_I8;

   procedure Decode_I8
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_8; Value : out Unsigned_8; Ok : in out Boolean)
   is
      Diff  : Integer_32 := 0;
      Dummy : Natural := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_Diff (Bank, Inst, S, Buf, Pos, Diff, Dummy, Ok);
      if Ok then
         Value := ISum8 (Pred, Diff);
      end if;
   end Decode_I8;

end Laz_Spot.Integers;
