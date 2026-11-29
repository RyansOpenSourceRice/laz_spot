with AUnit.Test_Suites; use AUnit.Test_Suites;
with Arithmetic_Tests;
with Chunks_Tests;
with Framing_Tests;
with Gpstime_Tests;
with Integer_Tests;
with Point10_Tests;
with Rgb_Tests;
with Special_Vlr_Tests;

package body All_Suites is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (Arithmetic_Tests.Suite);
      Result.Add_Test (Integer_Tests.Suite);
      Result.Add_Test (Chunks_Tests.Suite);
      Result.Add_Test (Framing_Tests.Suite);
      Result.Add_Test (Point10_Tests.Suite);
      Result.Add_Test (Gpstime_Tests.Suite);
      Result.Add_Test (Rgb_Tests.Suite);
      Result.Add_Test (Special_Vlr_Tests.Suite);
      return Result;
   end Suite;

end All_Suites;
