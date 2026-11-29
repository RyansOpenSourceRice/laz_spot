with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Chunks; use Laz_Spot.Chunks;
with Laz_Spot.Integers; use Laz_Spot.Integers;

package body Chunks_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Chunk table tests");
   end Name;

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

   procedure Check_Adaptive_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf    : Byte_Buffer (0 .. 511) := [others => 0];
      Pos    : Natural := 0;
      ES     : Stream;
      EB     : Corrector_Bank;
      E_Cnt  : Integer_Instance;
      E_Size : Integer_Instance;
      Ok     : Boolean := True;
      Prev_C : Integer_32 := 0;
      Prev_B : Integer_32 := 0;
      Got    : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num    : Natural := 0;
      First  : Unsigned_64 := 0;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 3);
      Init_Bank (EB);
      Init_Instance (E_Cnt, 32);
      Init_Instance (E_Size, 32);
      Encode_Init (ES);
      Encode_I32 (EB, E_Cnt, ES, Buf, Pos, Prev_C, 50_000, Ok);
      Prev_C := 50_000;
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev_B, 100_000, Ok);
      Prev_B := 100_000;
      Encode_I32 (EB, E_Cnt, ES, Buf, Pos, Prev_C, 50_000, Ok);
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev_B, 99_000, Ok);
      Prev_B := 99_000;
      Encode_I32 (EB, E_Cnt, ES, Buf, Pos, Prev_C, 1_000, Ok);
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev_B, 2_000, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Adaptive fixture encoded");
      Decode_Chunk_Table (Buf, 0, True, Got, Num, Ok);
      Assert (Ok, "Adaptive table decodes");
      Assert (Num = 3, "Three chunks");
      Assert (Got (0) = (Count => 50_000, Bytes => 100_000),
        "Chunk 1 entry");
      Assert (Got (1) = (Count => 50_000, Bytes => 99_000),
        "Chunk 2 entry");
      Assert (Got (2) = (Count => 1_000, Bytes => 2_000),
        "Chunk 3 entry");
      First := First_Chunk_Offset (227, True);
      Assert (First = 235, "First chunk after position field");
      Assert (Chunk_Offset (First, Got (0 .. 2), 0) = 235,
        "Chunk 1 offset");
      Assert (Chunk_Offset (First, Got (0 .. 2), 1) = 100_235,
        "Chunk 2 offset");
      Assert (Chunk_Offset (First, Got (0 .. 2), 2) = 199_235,
        "Chunk 3 offset");
   end Check_Adaptive_Round_Trip;

   procedure Check_Non_Adaptive_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf    : Byte_Buffer (0 .. 511) := [others => 0];
      Pos    : Natural := 0;
      ES     : Stream;
      EB     : Corrector_Bank;
      E_Size : Integer_Instance;
      Ok     : Boolean := True;
      Prev   : Integer_32 := 0;
      Got    : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num    : Natural := 0;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 3);
      Init_Bank (EB);
      Init_Instance (E_Size, 32);
      Encode_Init (ES);
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev, 1_000, Ok);
      Prev := 1_000;
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev, 950, Ok);
      Prev := 950;
      Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev, 1_250, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Non-adaptive fixture encoded");
      Decode_Chunk_Table (Buf, 0, False, Got, Num, Ok);
      Assert (Ok, "Non-adaptive table decodes");
      Assert (Num = 3, "Three chunks");
      Assert (Got (0).Count = 0 and Got (0).Bytes = 1_000,
        "Chunk 1 bytes only");
      Assert (Got (1).Bytes = 950, "Chunk 2 shrinks");
      Assert (Got (2).Bytes = 1_250, "Chunk 3 grows");
      Assert (First_Chunk_Offset (227, False) = 227,
        "Pointwise chunk at point data");
   end Check_Non_Adaptive_Round_Trip;

   procedure Check_Empty_Table
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf : Byte_Buffer (0 .. 15) := [others => 0];
      Pos : Natural := 0;
      Got : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num : Natural := 99;
      Ok  : Boolean := True;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 0);
      Decode_Chunk_Table (Buf, 0, True, Got, Num, Ok);
      Assert (Ok, "Empty table decodes");
      Assert (Num = 0, "Zero chunks");
   end Check_Empty_Table;

   procedure Check_Bad_Version
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf : Byte_Buffer (0 .. 15) := [others => 0];
      Pos : Natural := 0;
      Got : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num : Natural := 0;
      Ok  : Boolean := True;
   begin
      Put_U32_LE (Buf, Pos, 1);
      Put_U32_LE (Buf, Pos, 0);
      Decode_Chunk_Table (Buf, 0, False, Got, Num, Ok);
      Assert (not Ok, "Version 1 rejected");
   end Check_Bad_Version;

   procedure Check_Truncated_Table
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf : Byte_Buffer (0 .. 7) := [others => 0];
      Pos : Natural := 0;
      Got : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num : Natural := 0;
      Ok  : Boolean := True;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 2);
      Decode_Chunk_Table (Buf, 0, True, Got, Num, Ok);
      Assert (not Ok, "Header without stream fails cleanly");
   end Check_Truncated_Table;

   procedure Check_Zero_Count_Rejected
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf    : Byte_Buffer (0 .. 255) := [others => 0];
      Pos    : Natural := 0;
      ES     : Stream;
      EB     : Corrector_Bank;
      E_Cnt  : Integer_Instance;
      E_Size : Integer_Instance;
      Ok     : Boolean := True;
      Got    : Chunk_Array (0 .. 7) := [others => (0, 0)];
      Num    : Natural := 0;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 2);
      Init_Bank (EB);
      Init_Instance (E_Cnt, 32);
      Init_Instance (E_Size, 32);
      Encode_Init (ES);
      Encode_I32 (EB, E_Cnt, ES, Buf, Pos, 0, 5, Ok);
      Encode_I32 (EB, E_Size, ES, Buf, Pos, 0, 100, Ok);
      Encode_I32 (EB, E_Cnt, ES, Buf, Pos, 5, 0, Ok);
      Encode_I32 (EB, E_Size, ES, Buf, Pos, 100, 50, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Zero-count fixture encoded");
      Decode_Chunk_Table (Buf, 0, True, Got, Num, Ok);
      Assert (not Ok, "Empty chunk rejected");
   end Check_Zero_Count_Rejected;

   procedure Check_Small_Buffer_Rejected
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf    : Byte_Buffer (0 .. 255) := [others => 0];
      Pos    : Natural := 0;
      ES     : Stream;
      EB     : Corrector_Bank;
      E_Size : Integer_Instance;
      Ok     : Boolean := True;
      Small  : Chunk_Array (0 .. 1) := [others => (0, 0)];
      Num    : Natural := 0;
      Prev   : Integer_32 := 0;
   begin
      Put_U32_LE (Buf, Pos, 0);
      Put_U32_LE (Buf, Pos, 3);
      Init_Bank (EB);
      Init_Instance (E_Size, 32);
      Encode_Init (ES);
      for I in 1 .. 3 loop
         Encode_I32 (EB, E_Size, ES, Buf, Pos, Prev, 500, Ok);
         Prev := 500;
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Oversize fixture encoded");
      Decode_Chunk_Table (Buf, 0, False, Small, Num, Ok);
      Assert (not Ok, "Undersized caller buffer rejected");
   end Check_Small_Buffer_Rejected;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_Adaptive_Round_Trip'Access, "Adaptive round-trip");
      Register_Routine
        (T, Check_Non_Adaptive_Round_Trip'Access,
         "Non-adaptive round-trip");
      Register_Routine (T, Check_Empty_Table'Access, "Empty table");
      Register_Routine (T, Check_Bad_Version'Access, "Bad version");
      Register_Routine (T, Check_Truncated_Table'Access, "Truncated");
      Register_Routine
        (T, Check_Zero_Count_Rejected'Access, "Zero count");
      Register_Routine
        (T, Check_Small_Buffer_Rejected'Access, "Small buffer");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Chunks_Tests;
