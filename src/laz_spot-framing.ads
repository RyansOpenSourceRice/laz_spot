with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Special_Vlr; use Laz_Spot.Special_Vlr;

--  Chunk payload framing (LAZ 1.4 R1 clause 11.7): the uncompressed
--  first-record split per item, and the layer-table decode plus
--  layer offsets for formats 6-10 (Table 32).
--
--  This package stops at framing: item sizes come from the VLR item
--  records, first-record bytes split in VLR order, and each layer
--  gets a size and a payload offset. Field-level item decode is the
--  next slice. Callers validate the VLR with Valid_Combination
--  before framing; all bounds failures here give Ok = False.
package Laz_Spot.Framing
  with SPARK_Mode => On
is
   --  Item types that own Table 32 layers (Table 14 codes).
   Point14_Item    : constant := 10;
   RGB14_Item      : constant := 11;
   RGBNIR14_Item   : constant := 12;
   Wavepacket14_Item : constant := 13;
   Byte14_Item     : constant := 14;

   --  Always-present Point14 sub-layers (Table 32, layers 1-9).
   Point14_Layers : constant := 9;

   --  Layer-table entries for this item list, including the leading
   --  chunk size. Zero when no Point14 item is present (formats
   --  0-5 have no layer table). Byte14 contributes one entry per
   --  byte of its item size.
   function Layer_Entry_Count (Vlr : Byte_Buffer) return Natural
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then Payload_Complete (Vlr'Length);

   --  Byte offset of item Index within the uncompressed first
   --  record (items stored in VLR order, R1 11.7 Table 31).
   function Item_Offset (Vlr : Byte_Buffer; Index : Natural) return Natural
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then Payload_Complete (Vlr'Length)
       and then Index < Item_Count (Vlr'Length);

   type Layer_Array is array (Natural range <>) of Unsigned_32;

   --  Decode the layer table at Layer_Pos in Buf. Sizes holds the
   --  chunk size first, then one entry per Table 32 layer in order.
   --  Data_Start is the first layer payload byte. The chunk size
   --  must exceed 0 and the table must fit Buf; anything else gives
   --  Ok = False. Needs a Point14 item in Vlr.
   procedure Decode_Layer_Table
     (Vlr : Byte_Buffer; Buf : Byte_Buffer; Layer_Pos : Natural;
      Sizes : out Layer_Array; Num : out Natural;
      Chunk_Size : out Unsigned_32; Data_Start : out Natural;
      Ok : in out Boolean)
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then Payload_Complete (Vlr'Length)
       and then Buf'First = 0
       and then Sizes'First = 0;

   --  Payload offset of layer Index (0-based over the decoded
   --  slice): Data_Start plus earlier layer sizes. Pass the decoded
   --  slice (entries 0 .. Num - 1).
   function Layer_Offset
     (Sizes : Layer_Array; Index : Natural; Data_Start : Natural)
      return Natural
     with Pre => Sizes'First = 0 and then Index <= Sizes'Last;

end Laz_Spot.Framing;
