with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;

--  LAZ Special VLR payload (LAZ 1.4 R1 Table 8): the record with
--  User ID "laszip encoded" and Record ID 22204 that marks a file as
--  LAZ and carries the compression parameters. Item layouts follow
--  Tables 11-14. Buffers come from Las_Spot.Types: the cross-crate
--  boundary is buffer-exact by construction.
package Laz_Spot.Special_Vlr
  with SPARK_Mode => On
is
   Header_Length : constant := 34;
   Item_Length   : constant := 6;

   --  Largest item count that fits any VLR payload
   --  (34 + 6 * 10_916 = 65_530 <= 65_535).
   Max_Items : constant := 10_916;

   --  Compressor values (Table 9).
   No_Compression      : constant := 0;
   Pointwise           : constant := 1;
   Pointwise_Chunked   : constant := 2;
   Layered_Chunked     : constant := 3;

   --  The only coder (Table 8): arithmetic.
   Arithmetic_Coder : constant := 0;

   --  Adaptive chunk-size markers (Table 8).
   Adaptive_Zero : constant := 0;
   Adaptive_Max  : constant := 16#FFFF_FFFF#;

   --  Options bit 0: LAS 1.4 compatibility mode (must be 0).
   Compat_Mode_Bit : constant := 16#0000_0001#;

   type Item is record
      Item_Type    : Unsigned_16;
      Item_Size    : Unsigned_16;
      Item_Version : Unsigned_16;
   end record;

   type Type_Seq is array (Natural range <>) of Unsigned_16;

   type Header_Params is record
      Compressor       : Unsigned_16;
      Coder            : Unsigned_16;
      Version_Major    : Unsigned_8;
      Version_Minor    : Unsigned_8;
      Version_Revision : Unsigned_16;
      Options          : Unsigned_32;
      Chunk_Size       : Unsigned_32;
      Num_Items        : Unsigned_16;
   end record;

   --  Whole items in a payload of Len bytes (0 on truncation).
   function Item_Count (Payload_Len : Natural) return Natural is
     (if Payload_Len < Header_Length
        or else (Payload_Len - Header_Length) mod Item_Length /= 0
      then 0
      else Natural'Min
        ((Payload_Len - Header_Length) / Item_Length, Max_Items));

   --  Payload holds only whole items within structural limits.
   function Payload_Complete (Payload_Len : Natural) return Boolean is
     (Payload_Len >= Header_Length
      and then Payload_Len <= Header_Length + Max_Items * Item_Length
      and then (Payload_Len - Header_Length) mod Item_Length = 0);

   function Get_Item (Buf : Byte_Buffer; Index : Natural) return Item
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Buf'Length >= Header_Length
       and then Index < Item_Count (Buf'Length);

   function Parse_Params (Buf : Byte_Buffer) return Header_Params
     with Pre => Buf'First = 0 and then Buf'Length >= Header_Length;

   procedure Serialize_Params (P : Header_Params; Buf : out Byte_Buffer)
     with Pre => Buf'First = 0 and then Buf'Length >= Header_Length;

   procedure Serialize_Item
     (T : Item; Buf : in out Byte_Buffer; Off : Natural)
     with Pre => Buf'First <= Off
       and then Off <= Natural'Last - (Item_Length - 1)
       and then Off + (Item_Length - 1) <= Buf'Last;

   --  Both reserved special-EVLR fields are -1 (unused).
   function Has_No_Special_Evlrs (Buf : Byte_Buffer) return Boolean
     with Pre => Buf'First = 0 and then Buf'Length >= Header_Length;

   function Coder_Is_Arithmetic (P : Header_Params) return Boolean is
     (P.Coder = Arithmetic_Coder);

   function Is_Version_1_4 (P : Header_Params) return Boolean is
     (P.Version_Major = 1 and P.Version_Minor = 4);

   function Has_Compat_Mode (P : Header_Params) return Boolean is
     ((P.Options and Compat_Mode_Bit) /= 0);

   function Is_Adaptive (P : Header_Params) return Boolean is
     (P.Chunk_Size = Adaptive_Zero or P.Chunk_Size = Adaptive_Max);

   --  Table 9 point-type restrictions.
   function Compressor_Valid_For_Format
     (Compressor : Unsigned_16; Format : Unsigned_8) return Boolean is
     (case Compressor is
        when No_Compression => Format <= 10,
        when Pointwise | Pointwise_Chunked => Format <= 5,
        when Layered_Chunked => Format in 6 .. 10,
        when others => False);

   --  Adaptive chunking is only defined for PDRF 6-10.
   function Chunking_Valid_For_Format
     (Chunk_Size : Unsigned_32; Format : Unsigned_8) return Boolean is
     (if Chunk_Size = Adaptive_Zero or Chunk_Size = Adaptive_Max
      then Format in 6 .. 10
      else True);

   --  Required item version (Tables 11-13): 0 when uncompressed,
   --  else 2 for Point10/GPSTime11/RGB12/Byte, 1 for Wavepacket13,
   --  3 for Point14-family. Unknown types report 16#FFFF#.
   function Expected_Item_Version
     (Item_Type : Unsigned_16; Compressor : Unsigned_16)
      return Unsigned_16 is
     (if Compressor = No_Compression then 0
      elsif Item_Type = 0
        or Item_Type = 6
        or Item_Type = 7
        or Item_Type = 8
      then 2
      elsif Item_Type = 9 then 1
      elsif Item_Type >= 10 and Item_Type <= 14 then 3
      else 16#FFFF#);

   --  Disk size matches Table 13 (Byte/Byte14 accept any size).
   function Item_Size_Ok (T : Item) return Boolean is
     (case T.Item_Type is
        when 6 => T.Item_Size = 20,
        when 7 => T.Item_Size = 8,
        when 8 => T.Item_Size = 6,
        when 9 => T.Item_Size = 29,
        when 10 => T.Item_Size = 30,
        when 11 => T.Item_Size = 6,
        when 12 => T.Item_Size = 8,
        when 13 => T.Item_Size = 29,
        when 0 | 14 => True,
        when others => False);

   --  Item types build Format in Table 14 order, with an optional
   --  trailing Byte (PDRF 0-5) / Byte14 (PDRF 6-10) item.
   function Valid_Combination
     (Buf : Byte_Buffer; Format : Unsigned_8; Compressor : Unsigned_16)
      return Boolean
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Payload_Complete (Buf'Length);

   --  Sum of item sizes; compare against the header record length.
   function Described_Length (Buf : Byte_Buffer) return Natural
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Payload_Complete (Buf'Length);

end Laz_Spot.Special_Vlr;
