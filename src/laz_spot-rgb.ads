with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;

--  RGB12-item decode (LAZ 1.4 R1 clause 13.3, version 2): the color
--  channels of formats 2, 3 and 5. High and low bytes are coded
--  separately with red-then-green-then-blue correlation (green
--  rides the red delta, blue the truncated mean of both, clamped
--  at 255); gray points collapse Green and Blue onto Red.
--  Encode_Next mirrors the field order so tests round-trip
--  synthetic color series.
package Laz_Spot.Rgb
  with SPARK_Mode => On
is
   type Rgb_Triple is record
      Red   : Unsigned_16 := 0;
      Green : Unsigned_16 := 0;
      Blue  : Unsigned_16 := 0;
   end record;

   type Rgb_Context is record
      Changed  : Symbol_Codec (Symbols => 128);
      Red_Lo   : Symbol_Codec (Symbols => 256);
      Red_Hi   : Symbol_Codec (Symbols => 256);
      Green_Lo : Symbol_Codec (Symbols => 256);
      Green_Hi : Symbol_Codec (Symbols => 256);
      Blue_Lo  : Symbol_Codec (Symbols => 256);
      Blue_Hi  : Symbol_Codec (Symbols => 256);
      Prev     : Rgb_Triple;
   end record;

   --  (Re)start a context. First is the chunk's uncompressed lead
   --  item and becomes the predictor for the first compressed one.
   procedure Init_Context (C : out Rgb_Context; First : Rgb_Triple);

   --  Next color from the stream (Table 42 order).
   procedure Decode_Next
     (C : in out Rgb_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Rgb_Triple; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

   --  Store one color (Table 42 order), advancing the same state.
   procedure Encode_Next
     (C : in out Rgb_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Rgb_Triple; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

end Laz_Spot.Rgb;
