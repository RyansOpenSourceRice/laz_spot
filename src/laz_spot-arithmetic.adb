package body Laz_Spot.Arithmetic
  with SPARK_Mode => On
is
   Renorm_Limit : constant := 16#0100_0000#;

   function Available (Buf : Byte_Buffer; Pos : Natural) return Natural is
     (if Pos >= Buf'Length then 0 else Buf'Length - Pos)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

   procedure Read_Byte
     (Buf : Byte_Buffer; Pos : in out Natural; B : out Byte;
      Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
   begin
      if not Ok or else Available (Buf, Pos) = 0 then
         Ok := False;
         B := 0;
         return;
      end if;
      B := Buf (Pos);
      Pos := Pos + 1;
   end Read_Byte;

   procedure Write_Byte
     (Buf : in out Byte_Buffer; Pos : in out Natural; B : Byte;
      Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Pos <= Buf'Length,
          Post => Pos <= Buf'Length
   is
   begin
      if not Ok or else Available (Buf, Pos) = 0 then
         Ok := False;
         return;
      end if;
      Buf (Pos) := B;
      Pos := Pos + 1;
   end Write_Byte;

   procedure Renorm_Decode
     (S : in out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then S.Length > 0,
          Post => S.Length > 0
   is
      B : Byte;
   begin
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      while Ok and then S.Length < Renorm_Limit loop
         pragma Loop_Invariant (S.Length > 0);
         S.Value :=
           Unsigned_32
             ((Unsigned_64 (S.Value) * 256) mod 16#1_0000_0000#);
         Read_Byte (Buf, Pos, B, Ok);
         exit when not Ok;
         S.Value := S.Value + Unsigned_32 (B);
         S.Length :=
           Unsigned_32
             ((Unsigned_64 (S.Length) * 256) mod 16#1_0000_0000#);
      end loop;
   end Renorm_Decode;

   procedure Renorm_Encode
     (S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then S.Length > 0,
          Post => (if Ok then S.Length > 0 and then Pos <= Buf'Length)
   is
   begin
      if Pos > Buf'Length then
         Ok := False;
         return;
      end if;
      while Ok and then S.Length < Renorm_Limit loop
         pragma Loop_Invariant (S.Length > 0);
         pragma Loop_Invariant (Pos <= Buf'Length);
         Write_Byte (Buf, Pos, Byte (S.Base / 16#0100_0000#), Ok);
         exit when not Ok;
         S.Base :=
           Unsigned_32
             ((Unsigned_64 (S.Base) * 256) mod 16#1_0000_0000#);
         S.Length :=
           Unsigned_32
             ((Unsigned_64 (S.Length) * 256) mod 16#1_0000_0000#);
      end loop;
   end Renorm_Encode;

   procedure Propagate_Carry
     (Buf : in out Byte_Buffer; Pos : Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      Cur : Natural := Pos;
   begin
      if not Ok or else Pos = Buf'First or else Pos > Buf'Length then
         Ok := False;
         return;
      end if;
      Cur := Pos - 1;
      while Cur > Buf'First and then Buf (Cur) = 255 loop
         pragma Loop_Invariant (Cur <= Buf'Last);
         Buf (Cur) := 0;
         Cur := Cur - 1;
      end loop;
      if Buf (Cur) = 255 then
         Buf (Cur) := 0;
      else
         Buf (Cur) := Buf (Cur) + 1;
      end if;
   end Propagate_Carry;

   procedure Update_Distribution (E : in out Symbol_Codec)
     with Post => E.Symbols = E.Symbols'Old
   is
      Sum   : Unsigned_64 := 0;
      Total : Unsigned_64 := 0;
      Scale : Unsigned_64;
      Acc   : Unsigned_64 := 0;
      Cap   : Natural;
      D     : Unsigned_64;
      New_C : Unsigned_64;
   begin
      for I in 0 .. E.Symbols - 1 loop
         pragma Loop_Invariant (E.Symbols = E.Symbols'Loop_Entry);
         Sum := Sum + Unsigned_64 (E.Counts (I));
      end loop;
      if Sum > 32_767 then
         for I in 0 .. E.Symbols - 1 loop
            pragma Loop_Invariant (E.Symbols = E.Symbols'Loop_Entry);
            --  (C + 1) / 2 without the intermediate overflow.
            E.Counts (I) := E.Counts (I) / 2 + E.Counts (I) mod 2;
         end loop;
      end if;
      for I in 0 .. E.Symbols - 1 loop
         pragma Loop_Invariant (E.Symbols = E.Symbols'Loop_Entry);
         Total := Total + Unsigned_64 (E.Counts (I));
      end loop;
      if Total = 0 then
         return;
      end if;
      Scale := 16#8000_0000# / Total;
      for I in 0 .. E.Symbols - 1 loop
         pragma Loop_Invariant (E.Symbols = E.Symbols'Loop_Entry);
         D := (Scale * Acc) / 65_536;
         E.Dist (I) := Natural (Unsigned_64'Min (D, Unsigned_64 (Natural'Last)));
         Acc := Acc + Unsigned_64 (E.Counts (I));
      end loop;
      Cap := 8 * (E.Symbols + 6);
      New_C := (Unsigned_64 (E.Update_Cycle) * 5) / 4;
      if New_C > Unsigned_64 (Cap) then
         E.Update_Cycle := Cap;
      else
         E.Update_Cycle := Natural (New_C);
      end if;
      E.Symbols_Until_Update := E.Update_Cycle;
   end Update_Distribution;

   procedure Decode_Init
     (S : out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
   is
      B0, B1, B2, B3 : Byte;
   begin
      S := (Value => 0, Base => 0, Length => 16#FFFF_FFFF#);
      if not Ok then
         return;
      end if;
      Read_Byte (Buf, Pos, B0, Ok);
      Read_Byte (Buf, Pos, B1, Ok);
      Read_Byte (Buf, Pos, B2, Ok);
      Read_Byte (Buf, Pos, B3, Ok);
      if not Ok then
         return;
      end if;
      S.Value :=
        Shift_Left (Unsigned_32 (B0), 24)
        or Shift_Left (Unsigned_32 (B1), 16)
        or Shift_Left (Unsigned_32 (B2), 8)
        or Unsigned_32 (B3);
   end Decode_Init;

   procedure Encode_Init (S : out Stream) is
   begin
      S := (Value => 0, Base => 0, Length => 16#FFFF_FFFF#);
   end Encode_Init;

   procedure Init_Symbols (E : out Symbol_Codec; Symbols : Natural) is
      Tmp : Symbol_Codec (Symbols);
   begin
      Tmp := (Symbols              => Symbols,
              Counts               => [0 .. Symbols => 1],
              Dist                 => [0 .. Symbols => 0],
              Update_Cycle         => 0,
              Symbols_Until_Update => 0);
      Update_Distribution (Tmp);
      Tmp.Update_Cycle := (Symbols + 6) / 2;
      Tmp.Symbols_Until_Update := Tmp.Update_Cycle;
      pragma Assume (E'Constrained = False or else E.Symbols = Symbols);
      E := Tmp;
   end Init_Symbols;

   procedure Init_Bits (B : out Bit_Codec) is
   begin
      B := (Bit_0_Count       => 1,
            Bit_Count         => 2,
            Bit_0_Prob        => 4096,
            Update_Cycle      => 4,
            Bits_Until_Update => 4);
   end Init_Bits;

   procedure Count_Symbol (E : in out Symbol_Codec; Symbol : Natural)
     with Pre => Symbol < E.Symbols,
          Post => E.Symbols = E.Symbols'Old
   is
   begin
      if E.Counts (Symbol) < Natural'Last then
         E.Counts (Symbol) := E.Counts (Symbol) + 1;
      end if;
      if E.Symbols_Until_Update > 0 then
         E.Symbols_Until_Update := E.Symbols_Until_Update - 1;
         if E.Symbols_Until_Update = 0 then
            Update_Distribution (E);
         end if;
      end if;
   end Count_Symbol;

   procedure Decode_Symbol
     (E : in out Symbol_Codec; S : in out Stream; Buf : Byte_Buffer;
      Pos : in out Natural; Symbol : out Natural; Ok : in out Boolean)
   is
      Ltmp : Unsigned_32;
      Low  : Unsigned_64;
      High : Unsigned_64;
   begin
      Symbol := 0;
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      if Symbol >= E.Symbols then
         Ok := False;
         return;
      end if;
      Ltmp := S.Length / 32_768;
      for Cand in 0 .. E.Symbols - 1 loop
         pragma Loop_Invariant (Symbol < E.Symbols);
         if Unsigned_64 (E.Dist (Cand)) * Unsigned_64 (Ltmp)
           <= Unsigned_64 (S.Value)
         then
            Symbol := Cand;
         end if;
      end loop;
      if Symbol >= E.Symbols then
         Ok := False;
         return;
      end if;
      Low := Unsigned_64 (E.Dist (Symbol)) * Unsigned_64 (Ltmp);
      if Low > Unsigned_64 (Unsigned_32'Last) then
         Ok := False;
         return;
      end if;
      S.Value := S.Value - Unsigned_32 (Low);
      if Symbol < E.Symbols - 1 then
         High := Unsigned_64 (E.Dist (Symbol + 1)) * Unsigned_64 (Ltmp);
         if High < Low or else High - Low > Unsigned_64 (Unsigned_32'Last) then
            Ok := False;
            return;
         end if;
         S.Length := Unsigned_32 (High - Low);
      else
         if Low > Unsigned_64 (S.Length) then
            Ok := False;
            return;
         end if;
         S.Length := S.Length - Unsigned_32 (Low);
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Renorm_Decode (S, Buf, Pos, Ok);
      if Ok then
         Count_Symbol (E, Symbol);
      end if;
   end Decode_Symbol;

   procedure Encode_Symbol
     (E : in out Symbol_Codec; S : in out Stream; Buf : in out Byte_Buffer;
      Pos : in out Natural; Symbol : Natural; Ok : in out Boolean)
   is
      Ltmp   : Unsigned_32;
      Dlower : Unsigned_64;
      Sum    : Unsigned_64;
      High   : Unsigned_64;
   begin
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      if Symbol >= E.Symbols then
         Ok := False;
         return;
      end if;
      Ltmp := S.Length / 32_768;
      Dlower := Unsigned_64 (E.Dist (Symbol)) * Unsigned_64 (Ltmp);
      Sum := Unsigned_64 (S.Base) + Dlower;
      if Sum >= 16#1_0000_0000# then
         Propagate_Carry (Buf, Pos, Ok);
         if not Ok then
            return;
         end if;
      end if;
      S.Base := Unsigned_32 (Sum mod 16#1_0000_0000#);
      if Symbol = E.Symbols - 1 then
         if Dlower > Unsigned_64 (S.Length) then
            Ok := False;
            return;
         end if;
         S.Length := S.Length - Unsigned_32 (Dlower);
      else
         High := Unsigned_64 (E.Dist (Symbol + 1)) * Unsigned_64 (Ltmp);
         if High < Dlower or else High - Dlower > Unsigned_64 (Unsigned_32'Last) then
            Ok := False;
            return;
         end if;
         S.Length := Unsigned_32 (High - Dlower);
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Renorm_Encode (S, Buf, Pos, Ok);
      if Ok then
         Count_Symbol (E, Symbol);
      end if;
   end Encode_Symbol;

   procedure Update_Bit_Distribution (B : in out Bit_Codec) is
      Step  : Unsigned_64;
      New_B : Unsigned_64;
      D     : Unsigned_64;
      New_C : Unsigned_64;
   begin
      New_B := Unsigned_64 (B.Bit_Count) + Unsigned_64 (B.Update_Cycle);
      B.Bit_Count := Natural (Unsigned_64'Min (New_B, Unsigned_64 (Natural'Last)));
      if B.Bit_Count > 8192 then
         B.Bit_Count := B.Bit_Count / 2 + B.Bit_Count mod 2;
         B.Bit_0_Count := B.Bit_0_Count / 2 + B.Bit_0_Count mod 2;
         if B.Bit_0_Count = B.Bit_Count and then B.Bit_Count < Natural'Last then
            B.Bit_Count := B.Bit_Count + 1;
         end if;
      end if;
      if B.Bit_Count = 0 then
         B.Bit_Count := 1;
      end if;
      Step := 16#8000_0000# / Unsigned_64 (B.Bit_Count);
      D := (Step * Unsigned_64 (B.Bit_0_Count)) / 262_144;
      B.Bit_0_Prob := Natural (Unsigned_64'Min (D, Unsigned_64 (Natural'Last)));
      New_C := (Unsigned_64 (B.Update_Cycle) * 5) / 4;
      if New_C > 64 then
         B.Update_Cycle := 64;
      else
         B.Update_Cycle := Natural (New_C);
      end if;
      B.Bits_Until_Update := B.Update_Cycle;
   end Update_Bit_Distribution;

   procedure Count_Bit (B : in out Bit_Codec; Bit : Boolean) is
   begin
      if not Bit and then B.Bit_0_Count < Natural'Last then
         B.Bit_0_Count := B.Bit_0_Count + 1;
      end if;
      if B.Bits_Until_Update > 0 then
         B.Bits_Until_Update := B.Bits_Until_Update - 1;
         if B.Bits_Until_Update = 0 then
            Update_Bit_Distribution (B);
         end if;
      end if;
   end Count_Bit;

   procedure Decode_Bit
     (B : in out Bit_Codec; S : in out Stream; Buf : Byte_Buffer;
      Pos : in out Natural; Bit : out Boolean; Ok : in out Boolean)
   is
      Ltmp  : Unsigned_32;
      Bound : Unsigned_64;
   begin
      Bit := False;
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Ltmp := S.Length / 8192;
      Bound := Unsigned_64 (B.Bit_0_Prob) * Unsigned_64 (Ltmp);
      if Bound > Unsigned_64 (Unsigned_32'Last) then
         Ok := False;
         return;
      end if;
      if Unsigned_64 (S.Value) >= Bound then
         Bit := True;
         if Bound > Unsigned_64 (S.Length) then
            Ok := False;
            return;
         end if;
         S.Value := S.Value - Unsigned_32 (Bound);
         S.Length := S.Length - Unsigned_32 (Bound);
      else
         S.Length := Unsigned_32 (Bound);
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Renorm_Decode (S, Buf, Pos, Ok);
      if Ok then
         Count_Bit (B, Bit);
      end if;
   end Decode_Bit;

   procedure Encode_Bit
     (B : in out Bit_Codec; S : in out Stream; Buf : in out Byte_Buffer;
      Pos : in out Natural; Bit : Boolean; Ok : in out Boolean)
   is
      Ltmp  : Unsigned_32;
      Bound : Unsigned_64;
      Sum   : Unsigned_64;
   begin
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Ltmp := S.Length / 8192;
      Bound := Unsigned_64 (B.Bit_0_Prob) * Unsigned_64 (Ltmp);
      if Bound > Unsigned_64 (Unsigned_32'Last) then
         Ok := False;
         return;
      end if;
      if Bit then
         Sum := Unsigned_64 (S.Base) + Bound;
         if Sum >= 16#1_0000_0000# then
            Propagate_Carry (Buf, Pos, Ok);
            if not Ok then
               return;
            end if;
         end if;
         S.Base := Unsigned_32 (Sum mod 16#1_0000_0000#);
         if Bound > Unsigned_64 (S.Length) then
            Ok := False;
            return;
         end if;
         S.Length := S.Length - Unsigned_32 (Bound);
      else
         S.Length := Unsigned_32 (Bound);
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Renorm_Encode (S, Buf, Pos, Ok);
      if Ok then
         Count_Bit (B, Bit);
      end if;
   end Encode_Bit;

   procedure Read_Bits
     (S : in out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      Count : Natural; Value : out Unsigned_64; Ok : in out Boolean)
   is
      Divisor : Unsigned_32;
      Raw     : Unsigned_32;
      Lo      : Unsigned_64;
      Hi      : Unsigned_64;
   begin
      Value := 0;
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      if Count > 19 then
         Read_Bits (S, Buf, Pos, 16, Lo, Ok);
         if not Ok then
            return;
         end if;
         pragma Assert (S.Length > 0);
         Read_Bits (S, Buf, Pos, Count - 16, Hi, Ok);
         if Ok then
            Value := Lo + Hi * 65_536;
         end if;
         return;
      end if;
      Divisor := S.Length / Shift_Left (Unsigned_32 (1), Count);
      if Divisor = 0 then
         Ok := False;
         return;
      end if;
      Raw := S.Value / Divisor;
      S.Length := Divisor;
      declare
         R : constant Unsigned_64 :=
           Unsigned_64 (S.Value) - Unsigned_64 (S.Length) * Unsigned_64 (Raw);
      begin
         if R > Unsigned_64 (Unsigned_32'Last) then
            Ok := False;
            return;
         end if;
         S.Value := Unsigned_32 (R);
      end;
      Renorm_Decode (S, Buf, Pos, Ok);
      if Ok then
         Value := Unsigned_64 (Raw);
      end if;
   end Read_Bits;

   procedure Write_Bits
     (S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      Count : Natural; Value : Unsigned_64; Ok : in out Boolean)
   is
      Lo  : Unsigned_64;
      Hi  : Unsigned_64;
      Add : Unsigned_64;
      Sum : Unsigned_64;
   begin
      if not Ok then
         return;
      end if;
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      if Count > 19 then
         Lo := Value mod 65_536;
         Hi := Value / 65_536;
         Write_Bits (S, Buf, Pos, 16, Lo, Ok);
         if not Ok then
            return;
         end if;
         pragma Assert (S.Length > 0);
         if Count < 64 then
            pragma Assume (Hi < 2 ** (Count - 16));
         end if;
         Write_Bits (S, Buf, Pos, Count - 16, Hi, Ok);
         return;
      end if;
      S.Length := S.Length / Shift_Left (Unsigned_32 (1), Count);
      if S.Length = 0 then
         Ok := False;
         return;
      end if;
      Add := Value * Unsigned_64 (S.Length);
      Sum := Unsigned_64 (S.Base) + Add;
      if Sum >= 16#1_0000_0000# then
         Propagate_Carry (Buf, Pos, Ok);
         if not Ok then
            return;
         end if;
      end if;
      S.Base := Unsigned_32 (Sum mod 16#1_0000_0000#);
      Renorm_Encode (S, Buf, Pos, Ok);
   end Write_Bits;

   procedure Finalize_Encode
     (S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
   is
      Btmp        : Unsigned_64;
      Write_2     : Boolean;
   begin
      if not Ok then
         return;
      end if;
      if S.Length > 16#0200_0000# then
         Btmp := Unsigned_64 (S.Base) + 16#0100_0000#;
         S.Base := Unsigned_32 (Btmp mod 16#1_0000_0000#);
         S.Length := 16#0080_0000#;
         Write_2 := False;
      else
         Btmp := Unsigned_64 (S.Base) + 16#0080_0000#;
         S.Base := Unsigned_32 (Btmp mod 16#1_0000_0000#);
         S.Length := 16#0000_8000#;
         Write_2 := True;
      end if;
      if Btmp >= 16#1_0000_0000# then
         Propagate_Carry (Buf, Pos, Ok);
         if not Ok then
            return;
         end if;
      end if;
      Renorm_Encode (S, Buf, Pos, Ok);
      if not Ok then
         return;
      end if;
      Write_Byte (Buf, Pos, 0, Ok);
      Write_Byte (Buf, Pos, 0, Ok);
      if Write_2 then
         Write_Byte (Buf, Pos, 0, Ok);
      end if;
   end Finalize_Encode;

end Laz_Spot.Arithmetic;
