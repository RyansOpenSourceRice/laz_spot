with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Laz_Spot.Coherence;

--  laz_validate FILE... -- structural + LAZ coherence validator.
procedure Laz_Validate is
   Code : Ada.Command_Line.Exit_Status := 0;

   function Flags (R : Laz_Spot.Coherence.Report) return String is
      Result : Unbounded_String;
      procedure Flag (Bad : Boolean; Name : String) is
      begin
         if Bad then
            Append (Result, " " & Name);
         end if;
      end Flag;
   begin
      Flag (not R.Header_Ok, "header");
      Flag (not R.Vlr_Ok, "vlr");
      Flag (not R.Compressor_Ok, "compressor");
      Flag (not R.Chunking_Ok, "chunking");
      Flag (not R.Table_Ok, "chunk-table");
      Flag (not R.Sizes_Ok, "chunk-sizes");
      Flag (not R.Counts_Ok, "chunk-counts");
      Flag (not R.Layers_Ok, "layers");
      return To_String (Result);
   end Flags;

   procedure Check (Path : String) is
      R  : Laz_Spot.Coherence.Report;
      Ok : Boolean := True;
   begin
      Laz_Spot.Coherence.Check (Path, R, Ok);
      if not Ok then
         Put_Line (Path & ": UNREADABLE");
         Code := 1;
      elsif Laz_Spot.Coherence.Is_Valid (R) then
         Put_Line (Path & ": VALID");
      else
         Put_Line (Path & ": INVALID:" & Flags (R));
         Code := 1;
      end if;
   end Check;
begin
   if Ada.Command_Line.Argument_Count < 1 then
      Put_Line (Standard_Error, "usage: laz_validate FILE.laz [...]");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;
   for I in 1 .. Ada.Command_Line.Argument_Count loop
      Check (Ada.Command_Line.Argument (I));
   end loop;
   Ada.Command_Line.Set_Exit_Status (Code);
end Laz_Validate;
