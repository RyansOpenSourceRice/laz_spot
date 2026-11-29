with AUnit; use AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

--  m/l/cpr maps, single-context round-trips, channel switches,
--  absent layers, and truncated streams for the Point14 item.
package Point14_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);

   overriding function Name (T : Test) return Message_String;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Point14_Tests;
