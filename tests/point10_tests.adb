with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Point_Format_0; use Las_Spot.Point_Format_0;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Point10; use Laz_Spot.Point10;

package body Point10_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Point10 tests");
   end Name;

   function Mk
     (X, Y, Z : Integer_32; I : Unsigned_16; Flags, Cl : Unsigned_8;
      SA : Integer_8; UD : Unsigned_8; Src : Unsigned_16) return Point_0
   is
   begin
      return
        (X => X, Y => Y, Z => Z, Intensity => I, Flags => Flags,
         Classification => Cl, Scan_Angle => SA, User_Data => UD,
         Source_Id => Src);
   end Mk;

   procedure Check_Median
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      M : Streaming_Median;
   begin
      Assert (Median_Of (M) = 0, "Fresh median is zero");
      M := (Vals => [1, 5, 5, 8, 9], Drop_High => True);
      Median_Insert (M, 5);
      Assert (M.Vals = [1, 5, 5, 5, 8], "Equal value drops high end");
      Assert (not M.Drop_High, "Equal value flips direction");
      Median_Insert (M, 9);
      Assert (M.Vals = [5, 5, 5, 8, 9], "High value drops low end");
      Assert (not M.Drop_High, "High value keeps direction");
      M := (Vals => [1, 5, 5, 8, 9], Drop_High => True);
      Median_Insert (M, 0);
      Assert (M.Vals = [0, 1, 5, 5, 8], "Low value drops high end");
      Assert (M.Drop_High, "Low value keeps direction");
   end Check_Median;

   procedure Check_Maps
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Assert (Return_Map (1) (1) = 0, "m single return");
      Assert (Return_Map (1) (0) = 14, "m invalid combo");
      Assert (Return_Map (2) (1) = 1, "m first of two");
      Assert (Return_Level (3) (2) = 1, "l second of three");
      Assert (Return_Level (0) (7) = 7, "l edge combo");
   end Check_Maps;

   procedure Check_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type Points_8 is array (0 .. 7) of Point_0;
      --  Flags: bits 0-2 return, 3-5 count, 6 dir, 7 edge.
      First : constant Point_0 := Mk (0, 0, 0, 0, 16#09#, 2, 0, 0, 0);
      Sent  : constant Points_8 :=
        [Mk (1_000, -2_000, 500, 100, 16#09#, 2, 10, 7, 3),
         Mk (2_500, -1_500, 480, 100, 16#09#, 5, 10, 7, 3),
         Mk (1_000, -4_000, 900, 250, 16#12#, 5, -20, 7, 4),
         Mk (5_000, 6_000, -100, 0, 16#49#, 1, 0, 0, 0),
         Mk (4_900, 6_100, -90, 10, 16#49#, 1, 0, 9, 0),
         Mk (100_000, -200_000, 50_000, 65_535, 16#09#, 2, 90, 255,
           65_535),
         Mk (100_001, -199_999, 50_001, 65_535, 16#09#, 2, 90, 255,
           65_535),
         Mk (-50_000, 70_000, -60_000, 1, 16#00#, 0, -90, 0, 1)];
      Wire  : Byte_Buffer (0 .. 20) := [others => 0];
      Buf   : Byte_Buffer (0 .. 1023) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Point10_Context;
      Got   : Points_8;
      Back  : Point_0;
      Ok    : Boolean := True;
   begin
      Serialize (First, Wire);
      Assert (Parse (Wire) = First, "First item wire round-trip");
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_Next (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Chunk encoded");
      Assert (Pos < 600, "Eight points compress small");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Got'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Got (I) := Back;
      end loop;
      Assert (Ok, "Chunk decoded");
      Assert (Got = Sent, "Points round-trip");
   end Check_Round_Trip;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Point_0 := Mk (0, 0, 0, 0, 16#09#, 2, 0, 0, 0);
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Point10_Context;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos,
        Mk (100, 200, 300, 50, 16#09#, 2, 5, 1, 1), Ok);
      Encode_Next (E, ES, Buf, Pos,
        Mk (150, 250, 350, 60, 16#09#, 2, 5, 1, 1), Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Point10_Context;
         Back : Point_0;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
      begin
         Init_Context (D, First);
         Decode_Init (DS, Buf (0 .. 9), P2, Ok2);
         declare
            Count : Natural := 0;
         begin
            while Ok2 and then Count < 3 loop
               Decode_Next (D, DS, Buf (0 .. 9), P2, Back, Ok2);
               Count := Count + 1;
            end loop;
            Assert (not Ok2, "Short stream fails cleanly");
         end;
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Median'Access, "Median rule");
      Register_Routine (T, Check_Maps'Access, "m/l maps");
      Register_Routine (T, Check_Round_Trip'Access, "Round-trip");
      Register_Routine (T, Check_Truncated'Access, "Truncated");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Point10_Tests;
