with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Laz_Spot.Coherence;

package body Coherence_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Coherence checks");
   end Name;

   procedure Check_Vectors
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Names : constant array (0 .. 10) of String (1 .. 2) :=
        ["00", "01", "02", "03", "04", "05",
         "06", "07", "08", "09", "10"];
      R    : Laz_Spot.Coherence.Report;
      Ok   : Boolean := True;
   begin
      for N of Names loop
         Ok := True;
         Laz_Spot.Coherence.Check ("vectors/f" & N & ".laz", R, Ok);
         Assert (Ok, "f" & N & ": readable");
         Assert (Laz_Spot.Coherence.Is_Valid (R),
           "f" & N & ": coherent");
      end loop;
      Ok := True;
      Laz_Spot.Coherence.Check ("vectors/extra.laz", R, Ok);
      Assert (Ok, "extra: readable");
      Assert (Laz_Spot.Coherence.Is_Valid (R), "extra: coherent");
      Ok := True;
      Laz_Spot.Coherence.Check ("vectors/evlr.laz", R, Ok);
      Assert (Ok, "evlr: readable");
      Assert (Laz_Spot.Coherence.Is_Valid (R), "evlr: coherent");
      Ok := True;
      Laz_Spot.Coherence.Check ("vectors/f00.las", R, Ok);
      Assert (Ok, "raw: readable");
      Assert (Laz_Spot.Coherence.Is_Valid (R), "raw: coherent");
   end Check_Vectors;

   procedure Check_Malformed
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      R  : Laz_Spot.Coherence.Report;
      Ok : Boolean := True;
   begin
      Laz_Spot.Coherence.Check
        ("../fuzz/seeds/bad_item_version.laz", R, Ok);
      Assert (not Ok or else not Laz_Spot.Coherence.Is_Valid (R),
        "Malformed VLR is rejected");
   end Check_Malformed;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Vectors'Access, "Reference vectors");
      Register_Routine (T, Check_Malformed'Access, "Malformed rejection");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Coherence_Tests;
