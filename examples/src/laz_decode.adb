with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.File_Info;
with Laz_Spot.Reader;

--  laz_decode FILE.laz -- stream-decode every point and print a
--  count plus an FNV-1a 64-bit checksum of the uncompressed records.
procedure Laz_Decode is
   type Reader_Access is access Laz_Spot.Reader.Reader;
   I  : Laz_Spot.File_Info.Info;
   Ok : Boolean := True;
   Total : Unsigned_64 := 0;
   Hash  : Unsigned_64 := 16#CBF29CE484222325#;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Put_Line (Standard_Error, "usage: laz_decode FILE.laz");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;

   Laz_Spot.File_Info.Read (Ada.Command_Line.Argument (1), I, Ok);
   if not Ok then
      Put_Line (Standard_Error, "not a supported LAS 1.4 / LAZ file");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;

   declare
      R : constant Reader_Access := new Laz_Spot.Reader.Reader
        (Max_Chunk_Bytes => 2_000_000,
         Max_Chunk_Points => 50_000,
         Max_Table_Bytes => 1_000_000,
         Max_Point_Bytes => 15_550_000);
      Buf : Byte_Buffer (0 .. 1_048_575) := [others => 0];
      Got : Natural := 0;
      Rec : constant Natural := Natural (I.Header.Point_Rec_Length);
   begin
      Laz_Spot.Reader.Open (Ada.Command_Line.Argument (1), R.all, Ok);
      if not Ok then
         Put_Line (Standard_Error, "cannot open LAZ stream");
         Ada.Command_Line.Set_Exit_Status (1);
         return;
      end if;
      loop
         Laz_Spot.Reader.Next_Points (R.all, Buf, Got, Ok);
         exit when not Ok or else Got = 0;
         for B in 0 .. Got * Rec - 1 loop
            Hash := (Hash xor Unsigned_64 (Buf (B))) *
              Unsigned_64 (16#100000001B3#);
         end loop;
         Total := Total + Unsigned_64 (Got);
      end loop;
      if not Ok then
         Put_Line (Standard_Error, "decode failed");
         Ada.Command_Line.Set_Exit_Status (1);
         return;
      end if;
      Put_Line ("OK " & Total'Image & " points  fnv1a64 "
                & Hash'Image);
   end;
end Laz_Decode;
