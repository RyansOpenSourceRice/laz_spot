with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Framing; use Laz_Spot.Framing;
with Laz_Spot.Special_Vlr; use Laz_Spot.Special_Vlr;

package body Framing_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Framing tests");
   end Name;

   function Make_Vlr_2 return Byte_Buffer is
      Buf : Byte_Buffer (0 .. 34 + 6 * 2 - 1) := [others => 0];
      P   : constant Header_Params :=
        (Compressor => Pointwise_Chunked, Coder => Arithmetic_Coder,
         Version_Major => 1, Version_Minor => 4, Version_Revision => 3,
         Options => 0, Chunk_Size => 50_000, Num_Items => 2);
   begin
      Serialize_Params (P, Buf);
      Serialize_Item ((Item_Type => 6, Item_Size => 20,
        Item_Version => 2), Buf, 34);
      Serialize_Item ((Item_Type => 8, Item_Size => 6,
        Item_Version => 2), Buf, 40);
      return Buf;
   end Make_Vlr_2;

   function Make_Vlr_6 return Byte_Buffer is
      Buf : Byte_Buffer (0 .. 34 + 6 * 3 - 1) := [others => 0];
      P   : constant Header_Params :=
        (Compressor => Layered_Chunked, Coder => Arithmetic_Coder,
         Version_Major => 1, Version_Minor => 4, Version_Revision => 3,
         Options => 0, Chunk_Size => 50_000, Num_Items => 3);
   begin
      Serialize_Params (P, Buf);
      Serialize_Item ((Item_Type => 10, Item_Size => 30,
        Item_Version => 3), Buf, 34);
      Serialize_Item ((Item_Type => 11, Item_Size => 6,
        Item_Version => 3), Buf, 40);
      Serialize_Item ((Item_Type => 14, Item_Size => 2,
        Item_Version => 3), Buf, 46);
      return Buf;
   end Make_Vlr_6;

   procedure Check_First_Record_Split
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Vlr : constant Byte_Buffer := Make_Vlr_2;
   begin
      Assert (Described_Length (Vlr) = 26, "Point10+RGB12 = 26 bytes");
      Assert (Item_Offset (Vlr, 0) = 0, "First item at 0");
      Assert (Item_Offset (Vlr, 1) = 20, "RGB12 after Point10");
      Assert (Layer_Entry_Count (Vlr) = 0, "No layer table for 0-5");
   end Check_First_Record_Split;

   procedure Check_Layer_Count
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Vlr : constant Byte_Buffer := Make_Vlr_6;
   begin
      Assert (Described_Length (Vlr) = 38, "14+RGB+NIR bytes");
      Assert (Item_Offset (Vlr, 0) = 0, "Point14 at 0");
      Assert (Item_Offset (Vlr, 1) = 30, "RGB14 after Point14");
      Assert (Item_Offset (Vlr, 2) = 36, "Byte14 after RGB14");
      Assert (Layer_Entry_Count (Vlr) = 13,
        "1 + 9 Point14 + RGB14 + 2 Byte14");
   end Check_Layer_Count;

   procedure Put_U32_LE
     (Buf : in out Byte_Buffer; Pos : in out Natural; V : Unsigned_32)
   is
   begin
      Buf (Pos) := Byte (V and 16#FF#);
      Buf (Pos + 1) := Byte (Shift_Right (V, 8) and 16#FF#);
      Buf (Pos + 2) := Byte (Shift_Right (V, 16) and 16#FF#);
      Buf (Pos + 3) := Byte (Shift_Right (V, 24) and 16#FF#);
      Pos := Pos + 4;
   end Put_U32_LE;

   procedure Check_Layer_Table
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Vlr   : constant Byte_Buffer := Make_Vlr_6;
      Chunk : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 40;
      Sizes : Layer_Array (0 .. 15) := [others => 0];
      Num   : Natural := 0;
      Count : Unsigned_32 := 0;
      Start : Natural := 0;
      Ok    : Boolean := True;
   begin
      for I in Chunk'Range loop
         Chunk (I) := Byte (I mod 251);
      end loop;
      Pos := 40;
      Put_U32_LE (Chunk, Pos, 5_000);
      Put_U32_LE (Chunk, Pos, 120);
      Put_U32_LE (Chunk, Pos, 40);
      Put_U32_LE (Chunk, Pos, 8);
      Put_U32_LE (Chunk, Pos, 12);
      Put_U32_LE (Chunk, Pos, 0);
      Put_U32_LE (Chunk, Pos, 6);
      Put_U32_LE (Chunk, Pos, 4);
      Put_U32_LE (Chunk, Pos, 10);
      Put_U32_LE (Chunk, Pos, 200);
      Put_U32_LE (Chunk, Pos, 60);
      Put_U32_LE (Chunk, Pos, 15);
      Put_U32_LE (Chunk, Pos, 0);
      Decode_Layer_Table (Vlr, Chunk, 40, Sizes, Num, Count, Start,
        Ok);
      Assert (Ok, "Layer table decodes");
      Assert (Num = 13, "Thirteen entries");
      Assert (Count = 5_000, "Chunk holds 5000 points");
      Assert (Start = 92, "Payload follows 13-entry table");
      Assert (Sizes (0) = 5_000 and Sizes (5) = 0
        and Sizes (10) = 60 and Sizes (12) = 0, "Entries land");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 0, Start) = 92,
        "Chunk-size entry at start");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 1, Start) = 92,
        "Layer 1 at start");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 5, Start) = 272,
        "Empty layer still positioned");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 6, Start) = 272,
        "Next layer skips empty one");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 10, Start) = 492,
        "RGB layer after Point14");
      Assert (Layer_Offset (Sizes (0 .. Num - 1), 12, Start) = 567,
        "Last byte layer at end");
   end Check_Layer_Table;

   procedure Check_Layer_Errors
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Vlr2  : constant Byte_Buffer := Make_Vlr_2;
      Vlr6  : constant Byte_Buffer := Make_Vlr_6;
      Chunk : Byte_Buffer (0 .. 63) := [others => 0];
      Pos   : Natural := 0;
      Sizes : Layer_Array (0 .. 15) := [others => 0];
      Small : Layer_Array (0 .. 3) := [others => 0];
      Num   : Natural := 0;
      Count : Unsigned_32 := 0;
      Start : Natural := 0;
      Ok    : Boolean := True;
   begin
      Decode_Layer_Table (Vlr2, Chunk, 0, Sizes, Num, Count, Start,
        Ok);
      Assert (not Ok, "Formats 0-5 have no layer table");
      Ok := True;
      Pos := 0;
      Put_U32_LE (Chunk, Pos, 5_000);
      Put_U32_LE (Chunk, Pos, 120);
      declare
         Tiny : Byte_Buffer (0 .. 15) := [others => 0];
      begin
         for I in Tiny'Range loop
            Tiny (I) := Chunk (I);
         end loop;
         Decode_Layer_Table (Vlr6, Tiny, 0, Sizes, Num, Count, Start,
           Ok);
      end;
      Assert (not Ok, "Truncated table fails cleanly");
      Ok := True;
      Pos := 0;
      for I in 1 .. 13 loop
         Put_U32_LE (Chunk, Pos, 0);
      end loop;
      Decode_Layer_Table (Vlr6, Chunk, 0, Sizes, Num, Count, Start,
        Ok);
      Assert (not Ok, "Zero chunk size rejected");
      Ok := True;
      Pos := 0;
      Put_U32_LE (Chunk, Pos, 100);
      for I in 2 .. 13 loop
         Put_U32_LE (Chunk, Pos, 10);
      end loop;
      Decode_Layer_Table (Vlr6, Chunk, 0, Small, Num, Count, Start,
        Ok);
      Assert (not Ok, "Undersized caller buffer rejected");
   end Check_Layer_Errors;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_First_Record_Split'Access, "First-record split");
      Register_Routine
        (T, Check_Layer_Count'Access, "Layer entry count");
      Register_Routine
        (T, Check_Layer_Table'Access, "Layer table decode");
      Register_Routine
        (T, Check_Layer_Errors'Access, "Layer error paths");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Framing_Tests;
