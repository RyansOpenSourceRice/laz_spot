with AUnit.Test_Suites; use AUnit.Test_Suites;
with Special_Vlr_Tests;

package body All_Suites is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (Special_Vlr_Tests.Suite);
      return Result;
   end Suite;

end All_Suites;
