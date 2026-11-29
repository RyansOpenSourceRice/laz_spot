with All_Suites;
with AUnit.Run;
with AUnit.Reporter.Text;

procedure Runner is
   procedure Run_All is new AUnit.Run.Test_Runner (All_Suites.Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   Run_All (Reporter);
end Runner;
