with Interfaces; use Interfaces;
with Las_Spot.Header;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Special_Vlr;

--  File-level LAZ discovery and header normalization.
--
--  The LAS public header stores a LAZ point format with bits 6-7
--  set (LAZ 1.4 R1, section 2: values 128 .. 138 map to 0 .. 10).
--  Las_Spot intentionally parses raw LAS; this package is the LAZ
--  boundary that strips the compression marker before the decoded
--  header reaches Laz_Spot.Assembly.
--
--  All file access goes through Las_Spot.IO.  The record carries
--  the complete Special VLR payload (VLR data lengths are 16-bit)
--  so callers can inspect items without re-reading the file.
package Laz_Spot.File_Info
  with SPARK_Mode => Off
is
   Max_Vlr_Payload : constant := 65_535;

   type Info is record
      Header           : Las_Spot.Header.Public_Header;
      --  Point-format byte exactly as stored (compression bits included).
      Raw_Format       : Unsigned_8 := 0;
      --  True when bits 6 or 7 of the stored point format are set.
      Compression_Flag : Boolean := False;
      --  True when a "laszip encoded" / 22204 VLR was found.
      Has_Laz_Vlr      : Boolean := False;
      Laz_Vlr_Index    : Natural := 0;
      Params           : Laz_Spot.Special_Vlr.Header_Params :=
        (Compressor => 0, Coder => 0, Version_Major => 0,
         Version_Minor => 0, Version_Revision => 0, Options => 0,
         Chunk_Size => 0, Num_Items => 0);
      --  Special VLR payload, valid over 0 .. Vlr_Len - 1 when
      --  Has_Laz_Vlr is True.
      Vlr              : Byte_Buffer (0 .. Max_Vlr_Payload) :=
        [others => 0];
      Vlr_Len          : Natural := 0;
   end record;

   --  Read and normalize the header, walk the VLR chain, and decode
   --  the LAZ Special VLR.  Ok is False for a missing/unsupported
   --  LAS 1.4 file, a malformed VLR chain, or invalid LAZ parameters.
   --  A LAS 1.4 file without a LAZ VLR is accepted with compressor 0.
   procedure Read
     (Path : String; I : out Info; Ok : in out Boolean);

   function Item_Count (I : Info) return Natural;

   function Item (I : Info; Index : Natural)
      return Laz_Spot.Special_Vlr.Item
     with Pre => I.Has_Laz_Vlr
       and then Index < Item_Count (I);

   --  Logical PDRF (compression marker removed).
   function Format (I : Info) return Natural is
     (Natural (I.Header.Point_Format));

   --  Header point count (LAS 1.4 64-bit field; legacy files use
   --  the legacy count when the extended count is zero).
   function Point_Count (I : Info) return Unsigned_64 is
     (if I.Header.Point_Count /= 0 then I.Header.Point_Count
      else Unsigned_64 (I.Header.Legacy_Count));

   function Record_Length (I : Info) return Natural is
     (Natural (I.Header.Point_Rec_Length));

end Laz_Spot.File_Info;
