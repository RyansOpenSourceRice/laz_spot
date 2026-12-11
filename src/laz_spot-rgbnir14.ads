with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;

--  RGBNIR14-item decode (LAZ 1.4 R1 clause 14.3, version 3): the
--  RGB14 field logic on layer 11 plus the NIR channel on layer 12
--  (changed-bits plus mod-256 low/high differences), under the
--  same four scanner-channel contexts and 12.2 switch rules as
--  RGB14. Encode_Next mirrors both layers for tests.
package Laz_Spot.RgbNir14
  with SPARK_Mode => On
is
   type Ctx_Array is array (0 .. 3) of Rgb_Context;
   type Used_Flags is array (0 .. 3) of Boolean;

   type Nir_Codecs is record
      Changed : Symbol_Codec (Symbols => 4);
      Lo      : Symbol_Codec (Symbols => 256);
      Hi      : Symbol_Codec (Symbols => 256);
      Prev    : Unsigned_16 := 0;
   end record;

   type Nir_Array is array (0 .. 3) of Nir_Codecs;

   type RgbNir14_Context is record
      Rgb   : Ctx_Array;
      Nir   : Nir_Array;
      Used  : Used_Flags := [others => False];
      Cur   : Natural range 0 .. 3 := 0;
      First_Rgb : Rgb_Triple;
      First_Nir : Unsigned_16 := 0;
   end record;

    --  (Re)start with the chunk's uncompressed lead item.
    --  Lead_Ctx is the lead Point14 scanner channel; that context
    --  starts used with the lead values as predictors.
    procedure Init_Context
      (C : out RgbNir14_Context; First_Rgb : Rgb_Triple;
       First_Nir : Unsigned_16; Lead_Ctx : Natural := 0)
      with Pre => Lead_Ctx <= 3;

   --  Next color + NIR under point context Pt_Ctx (0..3), from
   --  their layer streams.
   procedure Decode_Next
     (C : in out RgbNir14_Context; Pt_Ctx : Natural;
      S_Rgb, S_Nir : in out Stream;
      Buf_Rgb, Buf_Nir : Byte_Buffer;
      Pos_Rgb, Pos_Nir : in out Natural;
      V : out Rgb_Triple; Nir : out Unsigned_16;
      Ok : in out Boolean)
     with Pre => Buf_Rgb'First = 0
       and then Buf_Rgb'Last < Natural'Last
       and then Buf_Nir'First = 0
       and then Buf_Nir'Last < Natural'Last
       and then Pt_Ctx <= 3;

   --  Store one color + NIR under point context Pt_Ctx (0..3).
   procedure Encode_Next
     (C : in out RgbNir14_Context; Pt_Ctx : Natural;
      S_Rgb, S_Nir : in out Stream;
      Buf_Rgb, Buf_Nir : in out Byte_Buffer;
      Pos_Rgb, Pos_Nir : in out Natural;
      V : Rgb_Triple; Nir : Unsigned_16; Ok : in out Boolean)
     with Pre => Buf_Rgb'First = 0
       and then Buf_Rgb'Last < Natural'Last
       and then Buf_Nir'First = 0
       and then Buf_Nir'Last < Natural'Last
       and then Pt_Ctx <= 3;

end Laz_Spot.RgbNir14;
