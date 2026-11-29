with AUnit; use AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

--  Arithmetic core round-trips: symbols, bits, raw values, plus
--  truncated-stream handling. Encode then decode; equality is the
--  check, Ok = False (never a raise) is the check for short input.
package Arithmetic_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);

   overriding function Name (T : Test) return Message_String;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Arithmetic_Tests;
