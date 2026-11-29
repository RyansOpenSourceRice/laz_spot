package body Laz_Spot.Arithmetic
  with SPARK_Mode => On
is
   Renorm_Limit : constant := 16#0100_0000#;

   function Available (Buf : Byte_Buffer; Pos : Natural) return Natural is
     (if Pos >= Buf'Length then 0 else Buf'Length - Pos);

   procedure Read_Byte
     (Buf : Byte_Buffer; Pos : in out Natural; B : out Byte;
      Ok : in out Boolean)
     with Pre => Buf'First = 0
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
   is
      B : Byte;
   begin
      while Ok and then S.Length < Renorm_Limit loop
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
   is
   begin
      while Ok and then S.Length < Renorm_Limit loop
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
     with Pre => Buf'First = 0 and then Pos <= Buf'Length
   is
      Cur : Natural := Pos;
   begin
      if not Ok or else Pos = Buf'First then
         Ok := False;
         return;
      end if;
      Cur := Pos - 1;
      while Cur > Buf'First and then Buf (Cur) = 255 loop
         Buf (Cur) := 0;
         Cur := Cur - 1;
      end loop;
      if Buf (Cur) = 255 then
         Buf (Cur) := 0;
      else
         Buf (Cur) := Buf (Cur) + 1;
      end if;
   end Propagate_Carry;

   procedure Update_Distribution (E : in out Symbol_Codec) is
      Sum   : Natural := 0;
      Total : Natural;
      Scale : Unsigned_64;
      Acc   : Natural := 0;
   begin
      for I in 0 .. E.Symbols - 1 loop
         Sum := Sum + E.Counts (I);
      end loop;
      if Sum > 32_767 then
         for I in 0 .. E.Symbols - 1 loop
            E.Counts (I) := (E.Counts (I) + 1) / 2;
         end loop;
      end if;
      Total := 0;
      for I in 0 .. E.Symbols - 1 loop
         Total := Total + E.Counts (I);
      end loop;
      Scale := 16#8000_0000# / Unsigned_64 (Total);
      for I in 0 .. E.Symbols - 1 loop
         E.Dist (I) :=
           Natural ((Scale * Unsigned_64 (Acc)) / 65_536);
         Acc := Acc + E.Counts (I);
      end loop;
      E.Update_Cycle :=
        Natural'Min (8 * (E.Symbols + 6), (E.Update_Cycle * 5) / 4);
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
   begin
      E := (Symbols              => Symbols,
            Counts               => [others => 1],
            Dist                 => [others => 0],
            Update_Cycle         => 0,
            Symbols_Until_Update => 0);
      Update_Distribution (E);
      E.Update_Cycle := (Symbols + 6) / 2;
      E.Symbols_Until_Update := E.Update_Cycle;
   end Init_Symbols;

   procedure Init_Bits (B : out Bit_Codec) is
   begin
      B := (Bit_0_Count       => 1,
            Bit_Count         => 2,
            Bit_0_Prob        => 4096,
            Update_Cycle      => 4,
            Bits_Until_Update => 4);
   end Init_Bits;

   procedure Count_Symbol (E : in out Symbol_Codec; Symbol : Natural) is
   begin
      E.Counts (Symbol) := E.Counts (Symbol) + 1;
      E.Symbols_Until_Update := E.Symbols_Until_Update - 1;
      if E.Symbols_Until_Update = 0 then
         Update_Distribution (E);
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
      Ltmp := S.Length / 32_768;
      for Cand in 0 .. E.Symbols - 1 loop
         if Unsigned_64 (E.Dist (Cand)) * Unsigned_64 (Ltmp)
           <= Unsigned_64 (S.Value)
         then
            Symbol := Cand;
         end if;
      end loop;
      Low := Unsigned_64 (E.Dist (Symbol)) * Unsigned_64 (Ltmp);
      S.Value := S.Value - Unsigned_32 (Low);
      if Symbol < E.Symbols - 1 then
         High := Unsigned_64 (E.Dist (Symbol + 1)) * Unsigned_64 (Ltmp);
         S.Length := Unsigned_32 (High - Low);
      else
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
         S.Length := S.Length - Unsigned_32 (Dlower);
      else
         High := Unsigned_64 (E.Dist (Symbol + 1)) * Unsigned_64 (Ltmp);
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
      Step : Unsigned_64;
   begin
      B.Bit_Count := B.Bit_Count + B.Update_Cycle;
      if B.Bit_Count > 8192 then
         B.Bit_Count := (B.Bit_Count + 1) / 2;
         B.Bit_0_Count := (B.Bit_0_Count + 1) / 2;
         if B.Bit_0_Count = B.Bit_Count then
            B.Bit_Count := B.Bit_Count + 1;
         end if;
      end if;
      Step := 16#8000_0000# / Unsigned_64 (B.Bit_Count);
      B.Bit_0_Prob :=
        Natural ((Step * Unsigned_64 (B.Bit_0_Count)) / 262_144);
      B.Update_Cycle := (B.Update_Cycle * 5) / 4;
      if B.Update_Cycle > 64 then
         B.Update_Cycle := 64;
      end if;
      B.Bits_Until_Update := B.Update_Cycle;
   end Update_Bit_Distribution;

   procedure Count_Bit (B : in out Bit_Codec; Bit : Boolean) is
   begin
      if not Bit then
         B.Bit_0_Count := B.Bit_0_Count + 1;
      end if;
      B.Bits_Until_Update := B.Bits_Until_Update - 1;
      if B.Bits_Until_Update = 0 then
         Update_Bit_Distribution (B);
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
      Ltmp := S.Length / 8192;
      Bound := Unsigned_64 (B.Bit_0_Prob) * Unsigned_64 (Ltmp);
      if Unsigned_64 (S.Value) >= Bound then
         Bit := True;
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
      Ltmp := S.Length / 8192;
      Bound := Unsigned_64 (B.Bit_0_Prob) * Unsigned_64 (Ltmp);
      if Bit then
         Sum := Unsigned_64 (S.Base) + Bound;
         if Sum >= 16#1_0000_0000# then
            Propagate_Carry (Buf, Pos, Ok);
            if not Ok then
               return;
            end if;
         end if;
         S.Base := Unsigned_32 (Sum mod 16#1_0000_0000#);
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
      if Count > 19 then
         Read_Bits (S, Buf, Pos, 16, Lo, Ok);
         Read_Bits (S, Buf, Pos, Count - 16, Hi, Ok);
         if Ok then
            Value := Lo + Hi * 65_536;
         end if;
         return;
      end if;
      Divisor := S.Length / Unsigned_32 (2 ** Count);
      Raw := S.Value / Divisor;
      S.Length := Divisor;
      S.Value :=
        Unsigned_32
          (Unsigned_64 (S.Value)
           - Unsigned_64 (S.Length) * Unsigned_64 (Raw));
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
      if Count > 19 then
         Lo := Value mod 65_536;
         Hi := Value / 65_536;
         Write_Bits (S, Buf, Pos, 16, Lo, Ok);
         Write_Bits (S, Buf, Pos, Count - 16, Hi, Ok);
         return;
      end if;
      S.Length := S.Length / Unsigned_32 (2 ** Count);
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
      Write_Byte (Buf, Pos, 0, Ok);
      Write_Byte (Buf, Pos, 0, Ok);
      if Write_2 then
         Write_Byte (Buf, Pos, 0, Ok);
      end if;
   end Finalize_Encode;

end Laz_Spot.Arithmetic;
