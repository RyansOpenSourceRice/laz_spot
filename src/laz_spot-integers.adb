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

   procedure Init_Bit_State (C : in out Integer_Codec) is
   begin
      C.Bit_0_Count := 1;
      C.Bit_Count := 2;
      C.Bit_0_Prob := 4096;
      C.Bit_Update_Cycle := 4;
      C.Bits_Until_Update := 4;
   end Init_Bit_State;

   procedure Init_Codec (C : out Integer_Codec; Bits : Width_Bits) is
   begin
      C.Bits := Bits;
      Init_Symbols (C.K, Bits + 1);
      for K in 1 .. Max_Corrector loop
         if K <= 8 then
            Init_Symbols (C.Correctors (K), 2 ** K);
         else
            Init_Symbols (C.Correctors (K), 256);
         end if;
      end loop;
      Init_Bit_State (C);
   end Init_Codec;

   procedure Encode_Bit_State
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Bit : Boolean; Ok : in out Boolean)
   is
      B : Bit_Codec :=
        (Bit_0_Count       => C.Bit_0_Count,
         Bit_Count         => C.Bit_Count,
         Bit_0_Prob        => C.Bit_0_Prob,
         Update_Cycle      => C.Bit_Update_Cycle,
         Bits_Until_Update => C.Bits_Until_Update);
   begin
      Encode_Bit (B, S, Buf, Pos, Bit, Ok);
      C.Bit_0_Count := B.Bit_0_Count;
      C.Bit_Count := B.Bit_Count;
      C.Bit_0_Prob := B.Bit_0_Prob;
      C.Bit_Update_Cycle := B.Update_Cycle;
      C.Bits_Until_Update := B.Bits_Until_Update;
   end Encode_Bit_State;

   procedure Decode_Bit_State
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Bit : out Boolean; Ok : in out Boolean)
   is
      B : Bit_Codec :=
        (Bit_0_Count       => C.Bit_0_Count,
         Bit_Count         => C.Bit_Count,
         Bit_0_Prob        => C.Bit_0_Prob,
         Update_Cycle      => C.Bit_Update_Cycle,
         Bits_Until_Update => C.Bits_Until_Update);
   begin
      Decode_Bit (B, S, Buf, Pos, Bit, Ok);
      C.Bit_0_Count := B.Bit_0_Count;
      C.Bit_Count := B.Bit_Count;
      C.Bit_0_Prob := B.Bit_0_Prob;
      C.Bit_Update_Cycle := B.Update_Cycle;
      C.Bits_Until_Update := B.Bits_Until_Update;
   end Decode_Bit_State;

   procedure Encode_C
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : Integer_32; Ok : in out Boolean)
   is
      K      : constant Natural := Find_K (C_Value);
      Mapped : Integer_64;
      High   : Integer_64;
   begin
      Encode_Symbol (C.K, S, Buf, Pos, K, Ok);
      if not Ok then
         return;
      end if;
      if K = 0 then
         Encode_Bit_State (C, S, Buf, Pos, C_Value = 1, Ok);
      elsif K = 32 then
         null;
      else
         if C_Value < 0 then
            Mapped := Integer_64 (C_Value) + Integer_64 (2 ** K) - 1;
         else
            Mapped := Integer_64 (C_Value) - 1;
         end if;
         if K <= 8 then
            Encode_Symbol
              (C.Correctors (K), S, Buf, Pos, Natural (Mapped), Ok);
         else
            High := Mapped / Integer_64 (2 ** (K - 8));
            Encode_Symbol
              (C.Correctors (K), S, Buf, Pos, Natural (High), Ok);
            if Ok then
               Write_Bits
                 (S, Buf, Pos, K - 8,
                  Unsigned_64
                    (Mapped mod Integer_64 (2 ** (K - 8))), Ok);
            end if;
         end if;
      end if;
   end Encode_C;

   procedure Decode_C
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : out Integer_32; Ok : in out Boolean)
   is
      K      : Natural := 0;
      Bit    : Boolean := False;
      Corr   : Natural := 0;
      Low    : Unsigned_64 := 0;
      Mapped : Integer_64 := 0;
   begin
      C_Value := 0;
      Decode_Symbol (C.K, S, Buf, Pos, K, Ok);
      if not Ok then
         return;
      end if;
      if K = 0 then
         Decode_Bit_State (C, S, Buf, Pos, Bit, Ok);
         if Ok then
            C_Value := (if Bit then 1 else 0);
         end if;
      elsif K = 32 then
         C_Value := Integer_32'First;
      elsif K <= 31 then
         Decode_Symbol (C.Correctors (K), S, Buf, Pos, Corr, Ok);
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
   end Decode_C;

   procedure Encode_I32
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Integer_32; Ok : in out Boolean)
   is
   begin
      if not Ok then
         return;
      end if;
      Encode_C (C, S, Buf, Pos, IDiff32 (Pred, Value), Ok);
   end Encode_I32;

   procedure Decode_I32
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Integer_32; Value : out Integer_32; Ok : in out Boolean)
   is
      Diff : Integer_32 := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_C (C, S, Buf, Pos, Diff, Ok);
      if Ok then
         Value := ISum32 (Pred, Diff);
      end if;
   end Decode_I32;

   procedure Encode_I16
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_16; Ok : in out Boolean)
   is
   begin
      if not Ok then
         return;
      end if;
      Encode_C (C, S, Buf, Pos, IDiff16 (Pred, Value), Ok);
   end Encode_I16;

   procedure Decode_I16
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_16; Value : out Unsigned_16; Ok : in out Boolean)
   is
      Diff : Integer_32 := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_C (C, S, Buf, Pos, Diff, Ok);
      if Ok then
         Value := ISum16 (Pred, Diff);
      end if;
   end Decode_I16;

   procedure Encode_I8
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_8; Ok : in out Boolean)
   is
   begin
      if not Ok then
         return;
      end if;
      Encode_C (C, S, Buf, Pos, IDiff8 (Pred, Value), Ok);
   end Encode_I8;

   procedure Decode_I8
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_8; Value : out Unsigned_8; Ok : in out Boolean)
   is
      Diff : Integer_32 := 0;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      Decode_C (C, S, Buf, Pos, Diff, Ok);
      if Ok then
         Value := ISum8 (Pred, Diff);
      end if;
   end Decode_I8;

end Laz_Spot.Integers;
