with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Ada.Directories;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Assembly;
with Laz_Spot.Coherence;
with Laz_Spot.File_Info;
with Laz_Spot.Reader;

package body Fuzz_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Malformed LAZ corpus");
   end Name;

   procedure Probe_Seed (Path : String) is
      Info : Laz_Spot.File_Info.Info;
      Rpt  : Laz_Spot.Coherence.Report;
      Ok   : Boolean := True;
      Seen : Natural := 0;
   begin
      Laz_Spot.File_Info.Read (Path, Info, Ok);
      if Ok then
         Laz_Spot.Coherence.Check (Path, Rpt, Ok);
      end if;

      declare
         R : Laz_Spot.Reader.Reader
           (Max_Chunk_Bytes => 200_000,
            Max_Chunk_Points => 200,
            Max_Table_Bytes => 20_000,
            Max_Point_Bytes => 62_200);
         Buf : Byte_Buffer (0 .. Laz_Spot.Assembly.Max_Rec - 1) :=
           [others => 0];
         Got : Natural := 0;
      begin
         Ok := True;
         Laz_Spot.Reader.Open (Path, R, Ok);
         if Ok then
            loop
               Laz_Spot.Reader.Next_Points (R, Buf, Got, Ok);
               exit when not Ok or else Got = 0;
               Seen := Seen + Got;
               exit when Seen >= 10_000;
            end loop;
         end if;
      end;

      --  Reaching here is the success condition; Seen is bounded.
      pragma Unreferenced (Seen);
   end Probe_Seed;

   procedure Check_Corpus
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use Ada.Directories;
      Search : Search_Type;
      Count  : Natural := 0;
   begin
      Start_Search
        (Search, "../fuzz/seeds", "*.laz",
         [Ordinary_File => True, others => False]);
      while More_Entries (Search) loop
         declare
            Item : Directory_Entry_Type;
         begin
            Get_Next_Entry (Search, Item);
            Probe_Seed (Full_Name (Item));
            Count := Count + 1;
         end;
      end loop;
      End_Search (Search);
      Assert (Count > 0, "Fuzz corpus non-empty");
   end Check_Corpus;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Corpus'Access, "Corpus survives");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Fuzz_Tests;
