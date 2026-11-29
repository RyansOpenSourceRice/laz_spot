with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Byte_Item; use Laz_Spot.Byte_Item;

--  BYTE14-item decode (LAZ 1.4 R1 clause 14.4, version 3): the
--  per-byte differences of Byte_Item under four scanner-channel
--  contexts (R1 12.2), one layer per byte. The context follows the
--  previously processed Point14 item, with the same copy/quirk
--  switch rules as RGB14. Encode_Next mirrors the state machine
--  for tests.
package Laz_Spot.Byte14
  with SPARK_Mode => On
is
   type Ctx_Set (Count : Natural) is record
      C0, C1, C2, C3 : Byte_Context (Count => Count);
   end record;

   type Used_Flags is array (0 .. 3) of Boolean;

   type Byte14_Context (Count : Natural) is record
      Ctx   : Ctx_Set (Count);
      Used  : Used_Flags := [others => False];
      Cur   : Natural range 0 .. 3 := 0;
      First : Byte_Buffer (1 .. Count);
   end record;

   --  (Re)start with the chunk's uncompressed lead bytes
   --  (1-based view of n bytes).
   procedure Init_Context (C : out Byte14_Context; First : Byte_Buffer)
     with Pre => First'First = 1
       and then First'Length = C.Count
       and then C.Count > 0;

   --  Next bytes under point context Pt_Ctx (0..3); V is a
   --  1-based view of n bytes.
   procedure Decode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Pt_Ctx <= 3
       and then V'First = 1
       and then V'Length = C.Count;

   --  Store n bytes under point context Pt_Ctx (0..3).
   procedure Encode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Byte_Buffer; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Pt_Ctx <= 3
       and then V'First = 1
       and then V'Length = C.Count;

end Laz_Spot.Byte14;
