with AUnit; use AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

--  Streaming-median rule, m/l tables, and Point10 encode/decode
--  round-trips over synthetic chunks.
package Point10_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);

   overriding function Name (T : Test) return Message_String;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Point10_Tests;
