with AUnit; use AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

--  LAZ Special VLR decode + item combination checks.
--  All vectors hand-built from LAZ 1.4 R1 Tables 8-14.
package Special_Vlr_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);

   overriding function Name (T : Test) return Message_String;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Special_Vlr_Tests;
