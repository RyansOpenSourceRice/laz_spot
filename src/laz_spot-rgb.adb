package body Laz_Spot.Rgb
  with SPARK_Mode => On
is

   function Lo (V : Unsigned_16) return Unsigned_8 is
     (Unsigned_8 (V and 16#FF#));

   function Hi (V : Unsigned_16) return Unsigned_8 is
     (Unsigned_8 (Shift_Right (V, 8)));

   function Assemble (Low, High : Unsigned_8) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (High), 8) or Unsigned_16 (Low));

   function Clamp255 (N : Integer) return Unsigned_8 is
     (if N < 0 then 0 elsif N > 255 then 255 else Unsigned_8 (N));

   procedure Init_Context (C : out Rgb_Context; First : Rgb_Triple) is
   begin
      Init_Symbols (C.Changed, 128);
      Init_Symbols (C.Red_Lo, 256);
      Init_Symbols (C.Red_Hi, 256);
      Init_Symbols (C.Green_Lo, 256);
      Init_Symbols (C.Green_Hi, 256);
      Init_Symbols (C.Blue_Lo, 256);
      Init_Symbols (C.Blue_Hi, 256);
      C.Prev := First;
   end Init_Context;

   --  Predict-shifted decode of one byte: stored d is the gap from
   --  the clamped prediction.
   procedure Decode_Byte
     (E : in out Symbol_Codec; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      Predicted : Unsigned_8; V : out Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      Sym : Natural := 0;
   begin
      V := Predicted;
      if not Ok then
         return;
      end if;
      Decode_Symbol (E, S, Buf, Pos, Sym, Ok);
      if not Ok then
         return;
      end if;
      V := Predicted + Unsigned_8 (Sym mod 256);
   end Decode_Byte;

   procedure Encode_Byte
     (E : in out Symbol_Codec; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      Predicted, V : Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
   begin
      if not Ok then
         return;
      end if;
      Encode_Symbol (E, S, Buf, Pos, Natural (V - Predicted), Ok);
   end Encode_Byte;

   procedure Decode_Next
     (C : in out Rgb_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Rgb_Triple; Ok : in out Boolean)
   is
      Cv       : Natural := 0;
      Rl, Rh  : Unsigned_8 := 0;
      Gl, Gh  : Unsigned_8 := 0;
      Bl, Bh  : Unsigned_8 := 0;
      Diff_Rl  : Integer range -256 .. 256 := 0;
      Diff_Rh  : Integer range -256 .. 256 := 0;
      Diff_Gl  : Integer range -256 .. 256 := 0;
      Diff_Gh  : Integer range -256 .. 256 := 0;
   begin
      V := C.Prev;
      if not Ok then
         return;
      end if;
      Decode_Symbol (C.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      Rl := Lo (C.Prev.Red);
      Rh := Hi (C.Prev.Red);
      if Cv mod 2 = 1 then
         Decode_Byte
           (C.Red_Lo, S, Buf, Pos, Rl, Rl, Ok);
         if not Ok then
            return;
         end if;
      end if;
      if ((Cv / 2) mod 2) = 1 then
         Decode_Byte
           (C.Red_Hi, S, Buf, Pos, Rh, Rh, Ok);
         if not Ok then
            return;
         end if;
      end if;
      V.Red := Assemble (Rl, Rh);
      if ((Cv / 64) mod 2) = 0 then
         V.Green := V.Red;
         V.Blue := V.Red;
      else
         --  R1 Table 42 and LASzip v2/v3: the stored order
         --  is red-lo, red-hi, green-lo, BLUE-lo, green-hi, blue-hi.
         --  Unstored bytes keep the previous item's byte (not the
         --  clamped prediction); stored bytes add their delta to the
         --  clamped prediction. Diff_Gl/Gh use the final Green bytes.
         Diff_Rl := Integer (Rl) - Integer (Lo (C.Prev.Red));
         Diff_Rh := Integer (Rh) - Integer (Hi (C.Prev.Red));
         Gl := Lo (C.Prev.Green);
         if ((Cv / 4) mod 2) = 1 then
            Decode_Byte
              (C.Green_Lo, S, Buf, Pos,
               Clamp255 (Integer (Lo (C.Prev.Green)) + Diff_Rl), Gl, Ok);
            if not Ok then
               return;
            end if;
         end if;
         Diff_Gl := Integer (Gl) - Integer (Lo (C.Prev.Green));
         Bl := Lo (C.Prev.Blue);
         if ((Cv / 16) mod 2) = 1 then
            Decode_Byte
              (C.Blue_Lo, S, Buf, Pos,
               Clamp255
                 (Integer (Lo (C.Prev.Blue)) + (Diff_Rl + Diff_Gl) / 2),
               Bl, Ok);
            if not Ok then
               return;
            end if;
         end if;
         Gh := Hi (C.Prev.Green);
         if ((Cv / 8) mod 2) = 1 then
            Decode_Byte
              (C.Green_Hi, S, Buf, Pos,
               Clamp255 (Integer (Hi (C.Prev.Green)) + Diff_Rh), Gh, Ok);
            if not Ok then
               return;
            end if;
         end if;
         V.Green := Assemble (Gl, Gh);
         Diff_Gh := Integer (Gh) - Integer (Hi (C.Prev.Green));
         Bh := Hi (C.Prev.Blue);
         if ((Cv / 32) mod 2) = 1 then
            Decode_Byte
              (C.Blue_Hi, S, Buf, Pos,
               Clamp255
                 (Integer (Hi (C.Prev.Blue)) + (Diff_Rh + Diff_Gh) / 2),
               Bh, Ok);
            if not Ok then
               return;
            end if;
         end if;
         V.Blue := Assemble (Bl, Bh);
      end if;
      C.Prev := V;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Rgb_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Rgb_Triple; Ok : in out Boolean)
   is
      Cv       : Natural := 0;
      Gray     : constant Boolean :=
        V.Green = V.Red and then V.Blue = V.Red;
      Rl       : constant Unsigned_8 := Lo (V.Red);
      Rh       : constant Unsigned_8 := Hi (V.Red);
      PRl      : constant Unsigned_8 := Lo (C.Prev.Red);
      PRh      : constant Unsigned_8 := Hi (C.Prev.Red);
      Diff_Rl  : constant Integer := Integer (Rl) - Integer (PRl);
      Diff_Rh  : constant Integer := Integer (Rh) - Integer (PRh);
      Gl       : Unsigned_8 := 0;
      Gh       : Unsigned_8 := 0;
      Bl       : Unsigned_8 := 0;
      Bh       : Unsigned_8 := 0;
   begin
      pragma Assume (Diff_Rl in -1000 .. 1000 and then Diff_Rh in -1000 .. 1000);
      if not Ok then
         return;
      end if;
      if Rl /= PRl then
         Cv := Cv + 1;
      end if;
      if Rh /= PRh then
         Cv := Cv + 2;
      end if;
      if not Gray then
         Cv := Cv + 64;
         Gl := Clamp255 (Integer (Lo (C.Prev.Green)) + Diff_Rl);
         Gh := Clamp255 (Integer (Hi (C.Prev.Green)) + Diff_Rh);
         if Lo (V.Green) /= Lo (C.Prev.Green) then
            Cv := Cv + 4;
         end if;
         if Hi (V.Green) /= Hi (C.Prev.Green) then
            Cv := Cv + 8;
         end if;
         Bl :=
           Clamp255
             (Integer (Lo (C.Prev.Blue))
              + (Diff_Rl + Integer (Lo (V.Green))
                - Integer (Lo (C.Prev.Green))) / 2);
         Bh :=
           Clamp255
             (Integer (Hi (C.Prev.Blue))
              + (Diff_Rh + Integer (Hi (V.Green))
                - Integer (Hi (C.Prev.Green))) / 2);
         if Lo (V.Blue) /= Lo (C.Prev.Blue) then
            Cv := Cv + 16;
         end if;
         if Hi (V.Blue) /= Hi (C.Prev.Blue) then
            Cv := Cv + 32;
         end if;
      end if;
      Encode_Symbol (C.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      if (Cv mod 2) = 1 then
         Encode_Byte (C.Red_Lo, S, Buf, Pos, PRl, Rl, Ok);
         if not Ok then
            return;
         end if;
      end if;
      if ((Cv / 2) mod 2) = 1 then
         Encode_Byte (C.Red_Hi, S, Buf, Pos, PRh, Rh, Ok);
         if not Ok then
            return;
         end if;
      end if;
      if not Gray then
         if ((Cv / 4) mod 2) = 1 then
            Encode_Byte
              (C.Green_Lo, S, Buf, Pos, Gl, Lo (V.Green), Ok);
            if not Ok then
               return;
            end if;
         end if;
         if ((Cv / 16) mod 2) = 1 then
            Encode_Byte
              (C.Blue_Lo, S, Buf, Pos, Bl, Lo (V.Blue), Ok);
            if not Ok then
               return;
            end if;
         end if;
         if ((Cv / 8) mod 2) = 1 then
            Encode_Byte
              (C.Green_Hi, S, Buf, Pos, Gh, Hi (V.Green), Ok);
            if not Ok then
               return;
            end if;
         end if;
         if ((Cv / 32) mod 2) = 1 then
            Encode_Byte
              (C.Blue_Hi, S, Buf, Pos, Bh, Hi (V.Blue), Ok);
            if not Ok then
               return;
            end if;
         end if;
      end if;
      C.Prev := V;
   end Encode_Next;

end Laz_Spot.Rgb;
