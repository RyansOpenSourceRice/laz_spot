with AUnit; use AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

--  Real LASzip reference vectors: whole-buffer assembly and the
--  streaming Reader must reproduce the uncompressed .las records
--  byte-for-byte for formats 0-10, extra bytes, and multi-chunk
--  files.
package E2E_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test);

   overriding function Name (T : Test) return Message_String;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end E2E_Tests;
