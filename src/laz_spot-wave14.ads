with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Wave_Packet; use Las_Spot.Wave_Packet;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Wave13; use Laz_Spot.Wave13;

--  Wavepacket14-item decode (LAZ 1.4 R1 clause 14.5, version 3):
--  the Wavepacket13 field logic under four scanner-channel
--  contexts (R1 12.2), all fields on layer 13. The context follows
--  the previously processed Point14 item, with the same
--  copy/quirk switch rules as RGB14. For the quirk path the
--  predictors (previous packet, offset-diff type) come from the
--  old context while the codecs and the running offset-diff state
--  stay with the new context; the decoded packet lands in the old
--  context. Encode_Next mirrors the state machine for tests.
package Laz_Spot.Wave14
  with SPARK_Mode => On
is
   type Ctx_Array is array (0 .. 3) of Wave13_Context;
   type Used_Flags is array (0 .. 3) of Boolean;

   type Wave14_Context is record
      Ctx   : Ctx_Array;
      Used  : Used_Flags := [others => False];
      Cur   : Natural range 0 .. 3 := 0;
      First : Packet;
   end record;

    --  (Re)start with the chunk's uncompressed lead packet.
    --  Lead_Ctx is the lead Point14 scanner channel; that context
    --  starts used with First as its predictor (R1 12.2, C++ init).
    procedure Init_Context
      (C : out Wave14_Context; First : Packet;
       Lead_Ctx : Natural := 0)
      with Pre => Lead_Ctx <= 3;

   --  Next packet under point context Pt_Ctx (0..3).
   procedure Decode_Next
     (C : in out Wave14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Packet; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Pt_Ctx <= 3;

   --  Store one packet under point context Pt_Ctx (0..3).
   procedure Encode_Next
     (C : in out Wave14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Packet; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Pt_Ctx <= 3;

end Laz_Spot.Wave14;
