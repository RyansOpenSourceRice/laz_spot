with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Ada.Streams.Stream_IO;
with Interfaces; use Interfaces;
with Las_Spot.Header;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Assembly;
with Laz_Spot.File_Info;
with Laz_Spot.Reader;
with Laz_Spot.Special_Vlr;

package body E2E_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Reference vector E2E tests");
   end Name;

   function Load (Path : String) return Byte_Buffer is
      F    : Ada.Streams.Stream_IO.File_Type;
      Size : Natural;
   begin
      Ada.Streams.Stream_IO.Open
        (F, Ada.Streams.Stream_IO.In_File, Path);
      Size := Natural (Ada.Streams.Stream_IO.Size (F));
      declare
         Result : Byte_Buffer (0 .. Size - 1) := [others => 0];
      begin
         Ada.Streams.Stream_IO.Set_Index (F, 1);
         Byte_Buffer'Read (Ada.Streams.Stream_IO.Stream (F), Result);
         Ada.Streams.Stream_IO.Close (F);
         return Result;
      end;
   end Load;

   procedure Check_Vector (Base : String) is
      Laz_Path : constant String := "vectors/" & Base & ".laz";
      Las_Path : constant String :=
        (if Base = "extra" then "vectors/extrabytes.las"
         else "vectors/" & Base & ".las");
      Info     : Laz_Spot.File_Info.Info;
      Ok       : Boolean := True;
      Points_At : Natural := 0;
      Table_Pos : Natural := 0;
      Rec      : Natural := 0;
      Count    : Unsigned_64 := 0;
      Need     : Natural := 0;
      File     : constant Byte_Buffer := Load (Laz_Path);
   begin
      Laz_Spot.File_Info.Read (Laz_Path, Info, Ok);
      Assert (Ok, Base & ": File_Info reads");
      Assert (Info.Has_Laz_Vlr, Base & ": LAZ VLR present");
      Assert (Info.Compression_Flag, Base & ": compression marker");

      Rec := Natural (Info.Header.Point_Rec_Length);
      Count := Laz_Spot.File_Info.Point_Count (Info);
      Assert (Count <= Unsigned_64 (Natural'Last / Rec),
        Base & ": point block fits Natural");
      Need := Natural (Count) * Rec;
      Points_At := Natural (Info.Header.Offset_To_Points);

      if Info.Params.Compressor = Laz_Spot.Special_Vlr.Pointwise_Chunked
        or else Info.Params.Compressor = Laz_Spot.Special_Vlr.Layered_Chunked
      then
         Table_Pos := Natural (Get_U64 (File, Points_At));
      end if;

      declare
         Points : Byte_Buffer (0 .. Need - 1) := [others => 0];
         Got    : Unsigned_64 := 0;
      begin
         Laz_Spot.Assembly.Decode_Points
           (Info.Vlr (0 .. Info.Vlr_Len - 1), File, Points_At, Table_Pos,
            Count, Natural (Info.Header.Point_Format), Rec,
            Info.Params.Chunk_Size, Info.Params.Compressor,
            Points, Got, Ok);
         Assert (Ok, Base & ": Assembly decode");
         Assert (Got = Count, Base & ": Assembly count");

         declare
            Ref     : constant Byte_Buffer := Load (Las_Path);
            Ref_H   : constant Las_Spot.Header.Public_Header :=
              Las_Spot.Header.Parse (Ref (0 .. 374));
            Ref_At  : constant Natural :=
              Natural (Ref_H.Offset_To_Points);
            Ref_Need : constant Natural :=
              Natural (Ref_H.Point_Count) *
              Natural (Ref_H.Point_Rec_Length);
            Diff    : Natural := 0;
         begin
            Assert (Ref_Need = Need, Base & ": reference size");
            for I in 0 .. Need - 1 loop
               if Points (I) /= Ref (Ref_At + I) then
                  Diff := Diff + 1;
               end if;
            end loop;
            Assert (Diff = 0, Base & ": Assembly byte-identical");
         end;

         declare
            R : Laz_Spot.Reader.Reader
              (Max_Chunk_Bytes => 200_000,
               Max_Chunk_Points => 2_000,
               Max_Table_Bytes => 20_000,
               Max_Point_Bytes => 700_000);
            Outb : Byte_Buffer (0 .. Need - 1) := [others => 0];
            Cursor : Natural := 0;
            Got_N : Natural := 0;
            Diff : Natural := 0;
         begin
            Laz_Spot.Reader.Open (Laz_Path, R, Ok);
            Assert (Ok, Base & ": Reader opens");
            loop
               declare
                  B : Byte_Buffer (0 .. 7 * Rec - 1) := [others => 0];
               begin
                  Laz_Spot.Reader.Next_Points (R, B, Got_N, Ok);
                  exit when not Ok or else Got_N = 0;
                  Outb (Cursor .. Cursor + Got_N * Rec - 1) :=
                    B (0 .. Got_N * Rec - 1);
                  Cursor := Cursor + Got_N * Rec;
               end;
            end loop;
            Assert (Ok, Base & ": Reader decode");
            Assert (Cursor = Need, Base & ": Reader count");
            Assert (Laz_Spot.Reader.Done (R), Base & ": Reader done");
            for I in 0 .. Need - 1 loop
               if Outb (I) /= Points (I) then
                  Diff := Diff + 1;
               end if;
            end loop;
            Assert (Diff = 0, Base & ": Reader matches Assembly");
         end;
      end;
   end Check_Vector;

   procedure Check_All_Vectors
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Names : constant array (0 .. 10) of String (1 .. 2) :=
        ["00", "01", "02", "03", "04", "05",
         "06", "07", "08", "09", "10"];
   begin
      for N of Names loop
         Check_Vector ("f" & N);
      end loop;
      Check_Vector ("extra");
      Check_Vector ("evlr");
   end Check_All_Vectors;

   procedure Check_Raw
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Info : Laz_Spot.File_Info.Info;
      Ok   : Boolean := True;
      File : constant Byte_Buffer := Load ("vectors/f00.las");
      H    : constant Las_Spot.Header.Public_Header :=
        Las_Spot.Header.Parse (File (0 .. 374));
      Need : constant Natural :=
        Natural (H.Point_Count) * Natural (H.Point_Rec_Length);
   begin
      Laz_Spot.File_Info.Read ("vectors/f00.las", Info, Ok);
      Assert (Ok, "raw LAS header accepted");
      Assert (not Info.Has_Laz_Vlr, "raw LAS has no LAZ VLR");
      Assert (Info.Params.Compressor = 0, "raw compressor");
      declare
         R : Laz_Spot.Reader.Reader
           (Max_Chunk_Bytes => 1_000,
            Max_Chunk_Points => 1_000,
            Max_Table_Bytes => 100,
            Max_Point_Bytes => 311_000);
         Outb : Byte_Buffer (0 .. Need - 1) := [others => 0];
         Buf  : Byte_Buffer (0 .. 200) := [others => 0];
         Got  : Natural := 0;
         Cur  : Natural := 0;
         Rec  : constant Natural := Natural (H.Point_Rec_Length);
      begin
         Laz_Spot.Reader.Open ("vectors/f00.las", R, Ok);
         Assert (Ok, "raw Reader opens");
         loop
            Laz_Spot.Reader.Next_Points (R, Buf, Got, Ok);
            exit when not Ok or else Got = 0;
            Outb (Cur .. Cur + Got * Rec - 1) := Buf (0 .. Got * Rec - 1);
            Cur := Cur + Got * Rec;
         end loop;
         Assert (Ok and Cur = Need, "raw Reader count");
         Assert
           (Outb = File (Natural (H.Offset_To_Points) ..
                         Natural (H.Offset_To_Points) + Need - 1),
            "raw Reader bytes");
      end;
   end Check_Raw;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_All_Vectors'Access, "Formats 0-10 and extra bytes");
      Register_Routine (T, Check_Raw'Access, "Raw LAS pass-through");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end E2E_Tests;
