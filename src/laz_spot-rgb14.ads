with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;

--  RGB14-item decode (LAZ 1.4 R1 clause 14.2, version 3): the RGB12
--  field logic under four scanner-channel contexts (R1 12.2). The
--  context follows the previously processed Point14 item. A switch
--  to an unused context copies the current previous item in as the
--  new initial item; a switch to a used context applies the 12.2
--  quirk (predict from the old context, advance the new
--  context's codecs, store the result back to the old context).
--  Encode_Next mirrors the same state machine for tests.
package Laz_Spot.Rgb14
  with SPARK_Mode => On
is
   type Ctx_Array is array (0 .. 3) of Rgb_Context;
   type Used_Flags is array (0 .. 3) of Boolean;

   type Rgb14_Context is record
      Ctx   : Ctx_Array;
      Used  : Used_Flags := [others => False];
      Cur   : Natural range 0 .. 3 := 0;
      First : Rgb_Triple;
   end record;

    --  (Re)start with the chunk's uncompressed lead item.
    --  Lead_Ctx is the lead Point14 scanner channel; that context
    --  starts used with First as its predictor.
    procedure Init_Context
      (C : out Rgb14_Context; First : Rgb_Triple;
       Lead_Ctx : Natural := 0)
      with Pre => Lead_Ctx <= 3;

   --  Next color under point context Pt_Ctx (0..3).
   procedure Decode_Next
     (C : in out Rgb14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Rgb_Triple; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Pt_Ctx <= 3;

   --  Store one color under point context Pt_Ctx (0..3).
   procedure Encode_Next
     (C : in out Rgb14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Rgb_Triple; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Pt_Ctx <= 3;

end Laz_Spot.Rgb14;
