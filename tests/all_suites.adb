with AUnit.Test_Suites; use AUnit.Test_Suites;
with Arithmetic_Tests;
with Byte14_Tests;
with Byte_Item_Tests;
with Chunks_Tests;
with Coherence_Tests;
with E2E_Tests;
with Fuzz_Tests;
with Framing_Tests;
with Gpstime_Tests;
with Integer_Tests;
with Point10_Tests;
with Point14_Tests;
with Rgb14_Tests;
with RgbNir14_Tests;
with Rgb_Tests;
with Special_Vlr_Tests;
with Wave13_Tests;
with Wave14_Tests;

package body All_Suites is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (Arithmetic_Tests.Suite);
      Result.Add_Test (Integer_Tests.Suite);
      Result.Add_Test (Chunks_Tests.Suite);
      Result.Add_Test (Framing_Tests.Suite);
      Result.Add_Test (Point10_Tests.Suite);
      Result.Add_Test (Point14_Tests.Suite);
      Result.Add_Test (Gpstime_Tests.Suite);
      Result.Add_Test (Rgb_Tests.Suite);
      Result.Add_Test (Byte_Item_Tests.Suite);
      Result.Add_Test (Wave13_Tests.Suite);
      Result.Add_Test (Rgb14_Tests.Suite);
      Result.Add_Test (RgbNir14_Tests.Suite);
      Result.Add_Test (Byte14_Tests.Suite);
      Result.Add_Test (Wave14_Tests.Suite);
      Result.Add_Test (E2E_Tests.Suite);
      Result.Add_Test (Coherence_Tests.Suite);
      Result.Add_Test (Fuzz_Tests.Suite);
      Result.Add_Test (Special_Vlr_Tests.Suite);
      return Result;
   end Suite;

end All_Suites;
