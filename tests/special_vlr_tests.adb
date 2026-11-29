with Ada.Directories;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot; use Las_Spot;
with Las_Spot.Header;
with Las_Spot.IO;
with Las_Spot.Point_Format_3;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Validate;
with Las_Spot.Vlr;
with Laz_Spot.Special_Vlr;

package body Special_Vlr_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Special VLR tests");
   end Name;

   procedure Check_Params_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use Laz_Spot.Special_Vlr;
      P    : constant Header_Params :=
        (Compressor       => Pointwise_Chunked,
         Coder            => Arithmetic_Coder,
         Version_Major    => 1,
         Version_Minor    => 4,
         Version_Revision => 0,
         Options          => 0,
         Chunk_Size       => 50_000,
         Num_Items        => 3);
      Buf  : Byte_Buffer (0 .. Header_Length - 1) := [others => 0];
      Back : Header_Params;
   begin
      Serialize_Params (P, Buf);
      Back := Parse_Params (Buf);
      Assert (Back.Compressor = Pointwise_Chunked, "Compressor kept");
      Assert (Coder_Is_Arithmetic (Back), "Arithmetic coder");
      Assert (Is_Version_1_4 (Back), "Version 1.4");
      Assert (not Has_Compat_Mode (Back), "No compat mode");
      Assert (not Is_Adaptive (Back), "Fixed chunking");
      Assert (Has_No_Special_Evlrs (Buf), "Special EVLRs unused");
      Assert (Back.Num_Items = 3, "Item count kept");
      Assert (Back.Chunk_Size = 50_000, "Chunk size kept");
      Assert (Compressor_Valid_For_Format (Back.Compressor, 3),
        "Chunked fits format 3");
      Assert (not Compressor_Valid_For_Format (Back.Compressor, 8),
        "Chunked rejects format 8");
      Assert (not Compressor_Valid_For_Format (99, 3),
        "Unknown compressor rejected");
      Assert (Chunking_Valid_For_Format (Back.Chunk_Size, 3),
        "Fixed chunking fits any format");
      Assert (not Chunking_Valid_For_Format (Adaptive_Max, 3),
        "Adaptive rejected for format 3");
      Assert (Chunking_Valid_For_Format (Adaptive_Zero, 8),
        "Adaptive fits format 8");
      Assert (Item_Count (52) = 3, "Three items in 52 bytes");
      Assert (Item_Count (34) = 0, "Bare header holds no items");
      Assert (Payload_Complete (52), "52-byte payload complete");
      Assert (not Payload_Complete (51), "51 bytes truncated");
   end Check_Params_Round_Trip;

   procedure Check_Items
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use Laz_Spot.Special_Vlr;
      Buf : Byte_Buffer (0 .. Header_Length + 3 * Item_Length - 1) :=
        [others => 0];
      A   : Item;
   begin
      Serialize_Item ((6, 20, 2), Buf, Header_Length);
      Serialize_Item ((7, 8, 2), Buf, Header_Length + 6);
      Serialize_Item ((8, 6, 2), Buf, Header_Length + 12);
      A := Get_Item (Buf, 0);
      Assert (A.Item_Type = 6 and A.Item_Size = 20, "Point10 decoded");
      Assert (Item_Size_Ok (Get_Item (Buf, 1)), "GPSTime size ok");
      Assert (Item_Size_Ok (Get_Item (Buf, 2)), "RGB size ok");
      Assert (not Item_Size_Ok ((Item_Type => 6, Item_Size => 19,
                                 Item_Version => 2)),
        "Wrong Point10 size rejected");
      Assert (Expected_Item_Version (9, Pointwise_Chunked) = 1,
        "Wavepacket13 wants version 1");
      Assert (Expected_Item_Version (10, Layered_Chunked) = 3,
        "Point14 wants version 3");
      Assert (Expected_Item_Version (6, No_Compression) = 0,
        "Uncompressed wants version 0");
      Assert (Expected_Item_Version (15, Pointwise_Chunked) = 16#FFFF#,
        "Unknown type unversioned");
      Assert (not Item_Size_Ok ((Item_Type => 15, Item_Size => 4,
                                 Item_Version => 0)),
        "Reserved type rejected");
   end Check_Items;

   procedure Check_Combinations
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use Laz_Spot.Special_Vlr;
      F3  : Byte_Buffer (0 .. Header_Length + 3 * Item_Length - 1) :=
        [others => 0];
      F8  : Byte_Buffer (0 .. Header_Length + 2 * Item_Length - 1) :=
        [others => 0];
      Bad : Byte_Buffer (0 .. Header_Length + 3 * Item_Length - 1) :=
        [others => 0];
   begin
      Serialize_Item ((6, 20, 2), F3, Header_Length);
      Serialize_Item ((7, 8, 2), F3, Header_Length + 6);
      Serialize_Item ((8, 6, 2), F3, Header_Length + 12);
      Assert (Valid_Combination (F3, 3, Pointwise_Chunked),
        "Format 3 combo valid");
      Assert (Described_Length (F3) = 34, "Format 3 describes 34 bytes");
      Assert (not Valid_Combination (F3, 2, Pointwise_Chunked),
        "Format 3 items are not format 2");
      Serialize_Item ((10, 30, 3), F8, Header_Length);
      Serialize_Item ((12, 8, 3), F8, Header_Length + 6);
      Assert (Valid_Combination (F8, 8, Layered_Chunked),
        "Format 8 combo valid");
      Assert (Described_Length (F8) = 38, "Format 8 describes 38 bytes");
      Serialize_Item ((7, 8, 2), Bad, Header_Length);
      Serialize_Item ((6, 20, 2), Bad, Header_Length + 6);
      Serialize_Item ((8, 6, 2), Bad, Header_Length + 12);
      Assert (not Valid_Combination (Bad, 3, Pointwise_Chunked),
        "Swapped order rejected");
      Serialize_Item ((6, 20, 0), Bad, Header_Length);
      Serialize_Item ((7, 8, 0), Bad, Header_Length + 6);
      Serialize_Item ((8, 6, 0), Bad, Header_Length + 12);
      Assert (not Valid_Combination (Bad, 3, Pointwise_Chunked),
        "Version 0 with compression rejected");
      Assert (Valid_Combination (Bad, 3, No_Compression),
        "Version 0 without compression valid");
   end Check_Combinations;

   procedure Check_E2E_Laz_Marker
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use Laz_Spot.Special_Vlr;
      Pay_Len : constant Natural := Header_Length + 3 * Item_Length;
      Path    : constant String := "test_laz3.laz";
      H       : Las_Spot.Header.Public_Header :=
        (File_Source_Id   => 0,
         Global_Encoding  => 0,
         Project_Guid     => [others => 0],
         Version_Major    => 1,
         Version_Minor    => 4,
         System_Id        => [others => ' '],
         Gen_Software     => [others => ' '],
         Creation_Day     => 1,
         Creation_Year    => 2026,
         Header_Size      => Las_Spot.Header.Header_Length,
         Offset_To_Points => 375 + 54 + Unsigned_32 (Pay_Len),
         VLR_Count        => 1,
         Point_Format     => 3,
         Point_Rec_Length =>
           Las_Spot.Point_Format_3.Record_Length,
         Legacy_Count     => 0,
         Legacy_By_Return => [others => 0],
         X_Scale => 0.01, Y_Scale => 0.01, Z_Scale => 0.01,
         X_Offset => 0.0, Y_Offset => 0.0, Z_Offset => 0.0,
         X_Max => 1.0, X_Min => 0.0,
         Y_Max => 1.0, Y_Min => 0.0,
         Z_Max => 1.0, Z_Min => 0.0,
         Waveform_Offset => 0,
         EVLR_Offset => 0,
         EVLR_Count => 0,
         Point_Count => 0,
         By_Return => [others => 0]);
      V    : constant Vlr.Vlr_Header :=
        (User_Id     => Las_Spot.Validate.Laz_User_Id,
         Record_Id   => Las_Spot.Validate.Laz_Record_Id,
         Data_Length => Unsigned_16 (Pay_Len),
         Description => To_Description ("laz"));
      VBuf : Byte_Buffer (0 .. Vlr.Header_Length - 1) := [others => 0];
      Pay  : Byte_Buffer (0 .. Header_Length + 3 * Item_Length - 1) :=
        [others => 0];
      Back : Las_Spot.Header.Public_Header;
      R    : Las_Spot.Validate.Report;
      P    : Header_Params;
   begin
      Serialize_Params
        ((Compressor       => Pointwise_Chunked,
          Coder            => Arithmetic_Coder,
          Version_Major    => 1,
          Version_Minor    => 4,
          Version_Revision => 0,
          Options          => 0,
          Chunk_Size       => 50_000,
          Num_Items        => 3),
         Pay (0 .. Header_Length - 1));
      Serialize_Item ((6, 20, 2), Pay, Header_Length);
      Serialize_Item ((7, 8, 2), Pay, Header_Length + 6);
      Serialize_Item ((8, 6, 2), Pay, Header_Length + 12);
      Assert (Las_Spot.IO.Write_Header (Path, H), "Header written");
      Vlr.Serialize (V, VBuf);
      Assert (Las_Spot.IO.Write_Raw_At (Path, 375, VBuf),
        "Special VLR written");
      Assert (Las_Spot.IO.Write_Raw_At (Path, 375 + 54, Pay),
        "Special payload written");
      Assert (Las_Spot.IO.Read_Header (Path, H), "Header reads");
      Assert (H.Point_Format = 3, "Format 3 advertised");
      Assert (Las_Spot.IO.Validate_File (Path, Back, R),
        "Validation ran");
      Assert (R.Is_Laz, "LAZ marker found by las_spot");
      Assert (R.Laz_Compressor = Pointwise_Chunked, "Compressor seen");
      Assert (Las_Spot.Validate.Is_Valid (R), "Structure valid");
      Assert (not Las_Spot.Validate.Points_Readable (R),
        "Compressed points not raw-readable");
      Assert (Las_Spot.IO.Read_Vlr_Data (Path, Back, 0, Pay),
        "Payload reads back");
      P := Parse_Params (Pay);
      Assert (Is_Version_1_4 (P), "Version 1.4 parsed");
      Assert (Coder_Is_Arithmetic (P), "Arithmetic coder parsed");
      Assert (Has_No_Special_Evlrs (Pay), "No special EVLRs");
      Assert (Valid_Combination (Pay, Back.Point_Format, P.Compressor),
        "Items match format 3");
      Assert (Described_Length (Pay)
        = Natural (Back.Point_Rec_Length),
        "Described length meets header record length");
      Ada.Directories.Delete_File (Path);
   end Check_E2E_Laz_Marker;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_Params_Round_Trip'Access, "Params round-trip");
      Register_Routine (T, Check_Items'Access, "Item checks");
      Register_Routine (T, Check_Combinations'Access, "Combinations");
      Register_Routine (T, Check_E2E_Laz_Marker'Access, "E2E LAZ marker");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Special_Vlr_Tests;
