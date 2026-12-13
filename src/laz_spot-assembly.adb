with Laz_Spot.Special_Vlr; use Laz_Spot.Special_Vlr;
with Laz_Spot.Chunks;
with Laz_Spot.Framing;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Point10;
with Laz_Spot.Gpstime;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;
with Laz_Spot.Byte_Item;
with Laz_Spot.Wave13;
with Laz_Spot.Point14; use Laz_Spot.Point14;
with Laz_Spot.Rgb14;
with Laz_Spot.RgbNir14;
with Laz_Spot.Wave14;
with Laz_Spot.Byte14;
with Las_Spot.Point_Format_0;
with Las_Spot.Point_Format_6;
with Las_Spot.Wave_Packet;

--  Chunk-to-point assembly body. One shared-stream chunk decoder
--  for formats 0-5 (R1 11.2-11.3, Table 22/23) and one layered
--  chunk decoder for formats 6-10 (R1 11.4, Tables 24/32).
--  Every file read is bounds-checked; short input reports
--  Ok = False, never a raise.
package body Laz_Spot.Assembly
  with SPARK_Mode => On
is

   --  Bounds-guard for a Need-byte read at Pos.
   procedure Have
     (File : Byte_Buffer; Pos, Need : Natural; Ok : in out Boolean)
     with Post =>
       (if Ok and then Need > 0
        then Pos <= File'Last - (Need - 1))
   is
   begin
      if not Ok then
         return;
      end if;
      --  Compare against File'Last rather than File'Length: a
      --  Natural'Last-sized image has a length of Natural'Last + 1,
      --  which does not fit in Natural.
      if Need = 0 then
         if Pos > 0 and then Pos - 1 > File'Last then
            Ok := False;
         end if;
      else
         if Pos > File'Last or else Need - 1 > File'Last - Pos then
            Ok := False;
         end if;
      end if;
   end Have;

   --  Append one flat record to the output image. Last-based bounds
   --  keep Natural'Last-sized images inside Natural.
   procedure Emit
     (Points : in out Byte_Buffer; Cursor : in out Natural;
      Rec : Byte_Buffer; Ok : in out Boolean)
     with Pre => Points'First = 0
       and then Rec'First = 0
       and then Rec'Last < Natural'Last
   is
   begin
      if not Ok then
         return;
      end if;
      if Rec'Last < Rec'First then
         return;
      end if;
      if Cursor > Points'Last
        or else Rec'Last > Points'Last - Cursor
        or else Cursor > Natural'Last - Rec'Length
      then
         Ok := False;
         return;
      end if;
      Points (Cursor .. Cursor + Rec'Length - 1) := Rec;
      Cursor := Cursor + Rec'Length;
   end Emit;

   --  Move one layer payload into its 0-based buffer. Kept out of the
   --  chunk loop so the big entity does not carry the element-by-element
   --  array updates, and so the bounds check is proved once.
   procedure Copy_Layer
     (Dst : in out Byte_Buffer; Src : Byte_Buffer;
      Off : Natural; N : Natural; Ok : in out Boolean)
     with Pre => Dst'First = 0
       and then Src'First = 0
       and then Src'Last < Natural'Last
       and then Off <= Src'Last
       and then N <= Src'Last - Off + 1
       and then (N = 0 or else N - 1 <= Dst'Last)
   is
   begin
      if not Ok then
         return;
      end if;
      for J in 0 .. N - 1 loop
         Dst (J) := Src (Off + J);
      end loop;
   end Copy_Layer;

   function U64 (N : Natural) return Unsigned_64 is
     (Unsigned_64 (N));
   function U64 (N : Unsigned_32) return Unsigned_64 is
     (Unsigned_64 (N));

   --  Accumulate one record-field size. A record never exceeds
   --  Max_Rec bytes, so a sum past that point means a corrupt item
   --  list: report Ok = False instead of letting the addition wrap.
   procedure Add_Field
     (Sum : in out Natural; N : Natural; Ok : in out Boolean)
     with Pre  => Sum <= Max_Rec,
          Post => Sum <= Max_Rec
   is
   begin
      if not Ok then
         return;
      end if;
      if N > Max_Rec - Sum then
         Ok := False;
         return;
      end if;
      Sum := Sum + N;
   end Add_Field;

   --  Shared-stream chunk for formats 0-5. FPos is the first
   --  record; Count includes it.
   procedure Decode_Chunk_05
     (Vlr : Byte_Buffer; File : Byte_Buffer; FPos : Natural;
      Count : Unsigned_64; Format : Natural; Rec_Len : Natural;
      N_Items : Natural; Has_Gps, Has_Rgb, Has_Wave : Boolean;
      Byte_N : Natural; Byte_Off : Natural;
      Points : in out Byte_Buffer; Cursor : in out Natural;
      Ok : in out Boolean)
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then File'First = 0
       and then File'Last < Natural'Last
       and then Points'First = 0
       and then FPos <= Natural'Last - Max_Chunk_Payload
       and then Rec_Len in 20 .. Max_Rec
       and then Byte_N <= Max_Extra
       and then Byte_N <= Rec_Len
       and then N_Items >= (if Byte_N > 0 then 2 else 1)
       and then (if Has_Gps then N_Items >= 2 else True)
       and then (if Has_Rgb
                 then N_Items >= (if Format = 2 then 2 else 3)
                 else True)
       and then N_Items <= Special_Vlr.Item_Count (Vlr'Length)
   is
      S    : Stream;
      PPos : Natural := FPos + Rec_Len;
      P0   : Las_Spot.Point_Format_0.Point_0;
      G0   : IEEE_Float_64 := 0.0;
      T0   : Rgb_Triple := (others => 0);
      W0   : Las_Spot.Wave_Packet.Packet :=
        (Descriptor => 0, Data_Offset => 0, Data_Size => 0,
         Location => 0.0, Dx => 0.0, Dy => 0.0, Dz => 0.0);
      B0   : Byte_Buffer (1 .. Natural'Max (Byte_N, 1)) :=
        [others => 0];
      C10  : Point10.Point10_Context;
      CG   : Gpstime.Gpstime_Context;
      CR   : Rgb.Rgb_Context;
      CW   : Wave13.Wave13_Context;
      CB   : Byte_Item.Byte_Context
        (Count => Natural'Max (Byte_N, 1));
      T20  : Byte_Buffer (0 .. 19) := [others => 0];
      T8   : Byte_Buffer (0 .. 7) := [others => 0];
      T6   : Byte_Buffer (0 .. 5) := [others => 0];
      T29  : Byte_Buffer (0 .. 28) := [others => 0];
      Rec  : Byte_Buffer (0 .. Max_Rec - 1) := [others => 0];
      P    : Las_Spot.Point_Format_0.Point_0;
      G    : IEEE_Float_64 := 0.0;
      T    : Rgb_Triple := (others => 0);
      W    : Las_Spot.Wave_Packet.Packet :=
        (Descriptor => 0, Data_Offset => 0, Data_Size => 0,
         Location => 0.0, Dx => 0.0, Dy => 0.0, Dz => 0.0);
      V    : Byte_Buffer (1 .. Natural'Max (Byte_N, 1)) :=
        [others => 0];
      Item : Special_Vlr.Item;
      Off  : Natural;
      K    : Unsigned_64 := 1;
   begin
      if not Ok then
         return;
      end if;
      if not Special_Vlr.Payload_Complete (Vlr'Length) then
         Ok := False;
         return;
      end if;
      --  First record items from their VLR-order offsets.
      Off := Framing.Item_Offset (Vlr, 0);
      if Off > Natural'Last - FPos then
         Ok := False;
         return;
      end if;
      Have (File, FPos + Off, 20, Ok);
      if not Ok then
         return;
      end if;
      T20 := File (FPos + Off .. FPos + Off + 19);
      P0 := Las_Spot.Point_Format_0.Parse (T20);
      Point10.Init_Context (C10, P0);
      Gpstime.Init_Context (CG, G0);
      Rgb.Init_Context (CR, T0);
      Wave13.Init_Context (CW, W0);
      Byte_Item.Init_Context (CB, B0 (1 .. Natural'Max (Byte_N, 1)));
      if Has_Gps then
         Off := Framing.Item_Offset (Vlr, 1);
         if Off > Natural'Last - FPos then
            Ok := False;
            return;
         end if;
         Have (File, FPos + Off, 8, Ok);
         if not Ok then
            return;
         end if;
         T8 := File (FPos + Off .. FPos + Off + 7);
         G0 := Get_F64 (T8, 0);
         Gpstime.Init_Context (CG, G0);
      end if;
      if Has_Rgb then
         Off := (if Format = 2 then Framing.Item_Offset (Vlr, 1)
                 else Framing.Item_Offset (Vlr, 2));
         if Off > Natural'Last - FPos then
            Ok := False;
            return;
         end if;
         Have (File, FPos + Off, 6, Ok);
         if not Ok then
            return;
         end if;
         T6 := File (FPos + Off .. FPos + Off + 5);
         T0 := (Get_U16 (T6, 0), Get_U16 (T6, 2), Get_U16 (T6, 4));
         Rgb.Init_Context (CR, T0);
      end if;
      if Has_Wave then
         Off := Framing.Item_Offset (Vlr, N_Items - (if Byte_N > 0 then 2 else 1));
         if Off > Natural'Last - FPos then
            Ok := False;
            return;
         end if;
         Have (File, FPos + Off, 29, Ok);
         if not Ok then
            return;
         end if;
         T29 := File (FPos + Off .. FPos + Off + 28);
         W0 := Las_Spot.Wave_Packet.Parse (T29);
         Wave13.Init_Context (CW, W0);
      end if;
      if Byte_N > 0 then
         if Byte_Off > Natural'Last - FPos then
            Ok := False;
            return;
         end if;
         Have (File, FPos + Byte_Off, Byte_N, Ok);
         if not Ok then
            return;
         end if;
         for I in 1 .. Byte_N loop
            B0 (I) := File (FPos + Byte_Off + I - 1);
         end loop;
         --  A zero-size byte item carries no bytes; Init_Context
         --  needs Count > 0, so only prime present bytes.
         Byte_Item.Init_Context (CB, B0 (1 .. Byte_N));
      end if;
      Decode_Init (S, File, PPos, Ok);
      if not Ok then
         return;
      end if;
      pragma Assert (S.Length > 0);
      --  Emit the lead record verbatim.
      Have (File, FPos, Rec_Len, Ok);
      if not Ok then
         return;
      end if;
      Rec (0 .. Rec_Len - 1) := File (FPos .. FPos + Rec_Len - 1);
      Emit (Points, Cursor, Rec (0 .. Rec_Len - 1), Ok);
      if not Ok then
         return;
      end if;
      --  Compressed followers in VLR item order.
      while Ok and then K < Count loop
         P := P0;
         G := G0;
         T := T0;
         W := W0;
         V (1 .. Byte_N) := B0 (1 .. Byte_N);
         for I in 0 .. N_Items - 1 loop
            Item := Get_Item (Vlr, I);
            case Item.Item_Type is
               when 6 =>
                  Point10.Decode_Next (C10, S, File, PPos, P, Ok);
               when 7 =>
                  Gpstime.Decode_Next (CG, S, File, PPos, G, Ok);
               when 8 =>
                  Rgb.Decode_Next (CR, S, File, PPos, T, Ok);
               when 9 =>
                  Wave13.Decode_Next (CW, S, File, PPos, W, Ok);
                when others =>
                   --  A zero-size byte item is a no-op (Init needs
                   --  Count > 0); otherwise decode all n bytes.
                   if Byte_N > 0 then
                      Byte_Item.Decode_Next (CB, S, File, PPos,
                                             V (1 .. Byte_N), Ok);
                   end if;
            end case;
            exit when not Ok;
         end loop;
         exit when not Ok;
         --  Rebuild the flat record: lead bytes first, then each
         --  decoded item at its VLR-order offset.
         Rec (0 .. Rec_Len - 1) := File (FPos .. FPos + Rec_Len - 1);
         for I in 0 .. N_Items - 1 loop
            Item := Get_Item (Vlr, I);
            Off := Framing.Item_Offset (Vlr, I);
            case Item.Item_Type is
               when 6 =>
                  if Off > Rec_Len - 20 then
                     Ok := False;
                     exit;
                  end if;
                  T20 := [others => 0];
                  Las_Spot.Point_Format_0.Serialize (P, T20);
                  Rec (Off .. Off + 19) := T20;
               when 7 =>
                  if Off > Rec_Len - 8 then
                     Ok := False;
                     exit;
                  end if;
                  Put_F64 (T8, 0, G);
                  Rec (Off .. Off + 7) := T8;
               when 8 =>
                  if Off > Rec_Len - 6 then
                     Ok := False;
                     exit;
                  end if;
                  Put_U16 (T6, 0, T.Red);
                  Put_U16 (T6, 2, T.Green);
                  Put_U16 (T6, 4, T.Blue);
                  Rec (Off .. Off + 5) := T6;
               when 9 =>
                  if Off > Rec_Len - 29 then
                     Ok := False;
                     exit;
                  end if;
                  T29 := [others => 0];
                  Las_Spot.Wave_Packet.Serialize (W, T29);
                  Rec (Off .. Off + 28) := T29;
                when others =>
                   if Off > Rec_Len - Byte_N then
                      Ok := False;
                      exit;
                   end if;
                   for J in 1 .. Byte_N loop
                      Rec (Off + J - 1) := V (J);
                   end loop;
            end case;
         end loop;
         Emit (Points, Cursor, Rec (0 .. Rec_Len - 1), Ok);
         P0 := P;
         G0 := G;
         T0 := T;
         W0 := W;
         B0 (1 .. Byte_N) := V (1 .. Byte_N);
         K := K + 1;
      end loop;
   end Decode_Chunk_05;

   --  Layered chunk for formats 6-10. FPos is the first record;
   --  Count includes it. Layers decode straight from the File
   --  image; only the nine Point14 layers need 0-based copies.
   procedure Decode_Chunk_610
     (Vlr : Byte_Buffer; File : Byte_Buffer; FPos : Natural;
      Count : Unsigned_64; Format : Natural; Rec_Len : Natural;
      N_Items : Natural; Has_Rgb14, Has_Nir, Has_Wave14 : Boolean;
      Byte_N : Natural;
      Points : in out Byte_Buffer; Cursor : in out Natural;
      Ok : in out Boolean)
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then File'First = 0
       and then File'Last < Natural'Last
       and then Points'First = 0
       and then FPos <= Natural'Last - Max_Chunk_Payload
       and then Rec_Len in 30 .. Max_Rec
       and then Byte_N <= Max_Extra
       and then Byte_N <= Rec_Len
       and then N_Items >= 1
       and then N_Items <= Special_Vlr.Item_Count (Vlr'Length)
   is
      Sizes     : Framing.Layer_Array (0 .. Max_Layers - 1) := [others => 0];
      Num       : Natural := 0;
      Tab_Count : Unsigned_32 := 0;
      Data_At   : Natural := 0;
      Extra_L   : Natural;
      L         : Natural;
      Sum       : Natural := 0;
      S1, S2, S3, S4, S5, S6, S7, S8, S9 : Natural := 0;
      N1, N2, N3, N4, N5, N6, N7, N8, N9 : Natural := 0;
      Off       : Natural;
      pragma Unreferenced (Format);
      Ss        : Stream_Array_9;
      Qs        : Layer_Positions := [others => 0];
      Present   : Layer_Set := [others => False];
      C14       : Point14_Context;
      P6_First  : Las_Spot.Point_Format_6.Point_6;
      P6        : Las_Spot.Point_Format_6.Point_6;
      T30       : Byte_Buffer (0 .. 29) := [others => 0];
      T6        : Byte_Buffer (0 .. 5) := [others => 0];
      T2        : Byte_Buffer (0 .. 1) := [others => 0];
      Lead_Ctx  : Natural := 0;
      T29       : Byte_Buffer (0 .. 28) := [others => 0];
      TB        : Byte_Buffer (1 .. Natural'Max (Byte_N, 1)) := [others => 0];
      Rec       : Byte_Buffer (0 .. Max_Rec - 1) := [others => 0];
      Ctx_Used  : Natural := 0;
      CRgb      : Rgb14.Rgb14_Context;
      CRgbNir   : RgbNir14.RgbNir14_Context;
      CW14      : Wave14.Wave14_Context;
      CB14      : Byte14.Byte14_Context (Count => Natural'Max (Byte_N, 1));
      F_Rgb     : Rgb_Triple := (others => 0);
      F_Nir     : Unsigned_16 := 0;
      F_Wave    : Las_Spot.Wave_Packet.Packet :=
        (Descriptor => 0, Data_Offset => 0, Data_Size => 0,
         Location => 0.0, Dx => 0.0, Dy => 0.0, Dz => 0.0);
      V_Rgb     : Rgb_Triple := (others => 0);
      V_Nir     : Unsigned_16 := 0;
      V_Wave    : Las_Spot.Wave_Packet.Packet :=
        (Descriptor => 0, Data_Offset => 0, Data_Size => 0,
         Location => 0.0, Dx => 0.0, Dy => 0.0, Dz => 0.0);
      V_Bytes   : Byte_Buffer (1 .. Natural'Max (Byte_N, 1)) := [others => 0];
      S_Rgb     : Stream;
      S_Nir     : Stream;
      S_W       : Stream;
      P_Rgb     : Natural := 0;
      P_Nir     : Natural := 0;
      P_W       : Natural := 0;
      Have_Rgb  : Boolean := False;
      Have_Nir  : Boolean := False;
      Have_W    : Boolean := False;
      Ss_B      : Byte14.Stream_Vec (1 .. Natural'Max (Byte_N, 1));
      Ps_B      : Byte14.Position_Vec (1 .. Natural'Max (Byte_N, 1)) :=
        [others => 0];
      Offs_B    : Byte14.Offset_Vec (1 .. Natural'Max (Byte_N, 1)) :=
        [others => 0];
      K         : Unsigned_64 := 1;
   begin
      if not Ok then
         return;
      end if;
      if not Special_Vlr.Payload_Complete (Vlr'Length) then
         Ok := False;
         return;
      end if;
      --  Lead Point14 record.
      Have (File, FPos, 30, Ok);
      if not Ok then
         return;
      end if;
      T30 := File (FPos .. FPos + 29);
      P6_First := Las_Spot.Point_Format_6.Parse (T30);
      Point14.Init_Context (C14, P6_First);
      Lead_Ctx :=
        Natural
          (Las_Spot.Point_Format_6.Scanner_Channel (P6_First));
      if Lead_Ctx > 3 then
         Ok := False;
         return;
      end if;
      --  Prime every extra context once.  Present extras re-prime
      --  below with their lead values; absent items never reach the
      --  decode path, but this keeps initialization flow total.
      Rgb14.Init_Context (CRgb, F_Rgb, Lead_Ctx);
      RgbNir14.Init_Context (CRgbNir, F_Rgb, F_Nir, Lead_Ctx);
      Wave14.Init_Context (CW14, F_Wave, Lead_Ctx);
      Byte14.Init_Context
        (CB14, TB (1 .. Natural'Max (Byte_N, 1)), Lead_Ctx);
      --  Lead extras from their VLR-order offsets.
      Off := 30;
      for I in 1 .. N_Items - 1 loop
         declare
            Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
         begin
            --  Off grows by at most Max_Extra per item; reject any
            --  value that would make FPos + Off + Max_Extra overflow.
            if Off > Natural'Last - FPos - Max_Extra then
               Ok := False;
               return;
            end if;
            case Item.Item_Type is
               when 11 =>
                  Have (File, FPos + Off, 6, Ok);
                  if not Ok then
                     return;
                  end if;
                  T6 := File (FPos + Off .. FPos + Off + 5);
                  F_Rgb := (Get_U16 (T6, 0), Get_U16 (T6, 2),
                            Get_U16 (T6, 4));
                  Rgb14.Init_Context (CRgb, F_Rgb, Lead_Ctx);
                  Off := Off + 6;
               when 12 =>
                  Have (File, FPos + Off, 8, Ok);
                  if not Ok then
                     return;
                  end if;
                  T6 := File (FPos + Off .. FPos + Off + 5);
                  T2 := File (FPos + Off + 6 .. FPos + Off + 7);
                  F_Rgb := (Get_U16 (T6, 0), Get_U16 (T6, 2),
                            Get_U16 (T6, 4));
                  F_Nir := Get_U16 (T2, 0);
                  RgbNir14.Init_Context
                    (CRgbNir, F_Rgb, F_Nir, Lead_Ctx);
                  Off := Off + 8;
               when 13 =>
                  Have (File, FPos + Off, 29, Ok);
                  if not Ok then
                     return;
                  end if;
                  T29 := File (FPos + Off .. FPos + Off + 28);
                  F_Wave := Las_Spot.Wave_Packet.Parse (T29);
                  Wave14.Init_Context (CW14, F_Wave, Lead_Ctx);
                  Off := Off + 29;
               when 14 =>
                  Have (File, FPos + Off, Byte_N, Ok);
                  if not Ok then
                     return;
                  end if;
                  for J in 1 .. Byte_N loop
                     TB (J) := File (FPos + Off + J - 1);
                  end loop;
                  Byte14.Init_Context
                    (CB14, TB (1 .. Natural'Max (Byte_N, 1)),
                     Lead_Ctx);
                  Off := Off + Byte_N;
               when others =>
                  Ok := False;
                  return;
            end case;
            exit when not Ok;
         end;
      end loop;
      if Off /= Rec_Len then
         Ok := False;
         return;
      end if;
      --  Layer table right after the lead record.
      Framing.Decode_Layer_Table
        (Vlr, File, FPos + Rec_Len, Sizes, Num, Tab_Count, Data_At, Ok);
      if not Ok then
         return;
      end if;
      if U64 (Tab_Count) /= Count then
         Ok := False;
         return;
      end if;
      --  Expected entries: chunk size + 9 Point14 + extras.
      Extra_L := (if Has_Rgb14 then 1 else 0)
        + (if Has_Nir then 2 else 0)
        + (if Has_Wave14 then 1 else 0)
        + (if Byte_N > 0 then Byte_N else 0);
      if Num /= 10 + Extra_L then
         Ok := False;
         return;
      end if;
      --  Payload cap over the Point14 layers (U64 avoids any
      --  Unsigned_32-to-Natural conversion overflow).
      for I in 1 .. 9 loop
         if U64 (Sizes (I)) > Unsigned_64 (Max_Chunk_Payload) - U64 (Sum) then
            Ok := False;
            return;
         end if;
         Sum := Sum + Natural (Sizes (I));
      end loop;
      S1 := Natural (Sizes (1));
      S2 := Natural (Sizes (2));
      S3 := Natural (Sizes (3));
      S4 := Natural (Sizes (4));
      S5 := Natural (Sizes (5));
      S6 := Natural (Sizes (6));
      S7 := Natural (Sizes (7));
      S8 := Natural (Sizes (8));
      S9 := Natural (Sizes (9));
      N1 := (if S1 = 0 then 0 else S1 - 1);
      N2 := (if S2 = 0 then 0 else S2 - 1);
      N3 := (if S3 = 0 then 0 else S3 - 1);
      N4 := (if S4 = 0 then 0 else S4 - 1);
      N5 := (if S5 = 0 then 0 else S5 - 1);
      N6 := (if S6 = 0 then 0 else S6 - 1);
      N7 := (if S7 = 0 then 0 else S7 - 1);
      N8 := (if S8 = 0 then 0 else S8 - 1);
      N9 := (if S9 = 0 then 0 else S9 - 1);
      --  Layer payloads live and die in this block: the nine
      --  bounds are discriminants, so the buffer object is
      --  created here with its final sizes.
      declare
         C1 : constant Natural := N1;
         C2 : constant Natural := N2;
         C3 : constant Natural := N3;
         C4 : constant Natural := N4;
         C5 : constant Natural := N5;
         C6 : constant Natural := N6;
         C7 : constant Natural := N7;
         C8 : constant Natural := N8;
         C9 : constant Natural := N9;
         Lb : Layer_Buffers (C1, C2, C3, C4, C5, C6, C7, C8, C9);
      begin
         Lb.B1 := [others => 0];
         Lb.B2 := [others => 0];
         Lb.B3 := [others => 0];
         Lb.B4 := [others => 0];
         Lb.B5 := [others => 0];
         Lb.B6 := [others => 0];
         Lb.B7 := [others => 0];
         Lb.B8 := [others => 0];
         Lb.B9 := [others => 0];
      --  Copy the nine Point14 layers into 0-based buffers,
      --  skipping empties (they read as the lead record).
      for I in 1 .. 9 loop
         Off := Framing.Layer_Offset (Sizes, I, Data_At);
         case I is
            when 1 =>
               if S1 > 0 then
                  Have (File, Off, S1, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B1, File, Off, S1, Ok);
               end if;
            when 2 =>
               if S2 > 0 then
                  Have (File, Off, S2, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B2, File, Off, S2, Ok);
               end if;
            when 3 =>
               if S3 > 0 then
                  Have (File, Off, S3, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B3, File, Off, S3, Ok);
               end if;
            when 4 =>
               if S4 > 0 then
                  Have (File, Off, S4, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B4, File, Off, S4, Ok);
               end if;
            when 5 =>
               if S5 > 0 then
                  Have (File, Off, S5, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B5, File, Off, S5, Ok);
               end if;
            when 6 =>
               if S6 > 0 then
                  Have (File, Off, S6, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B6, File, Off, S6, Ok);
               end if;
            when 7 =>
               if S7 > 0 then
                  Have (File, Off, S7, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B7, File, Off, S7, Ok);
               end if;
            when 8 =>
               if S8 > 0 then
                  Have (File, Off, S8, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B8, File, Off, S8, Ok);
               end if;
            when 9 =>
               if S9 > 0 then
                  Have (File, Off, S9, Ok);
                  if not Ok then
                     return;
                  end if;
                  Copy_Layer (Lb.B9, File, Off, S9, Ok);
               end if;
         end case;
      end loop;
      Qs := [others => 0];
      for I in 1 .. 9 loop
         Present (I) := Sizes (I) > 0;
      end loop;
      --  Prime only present layers; empties read as the lead
      --  record and their streams stay untouched.
      if S1 > 0 then
         Decode_Init (Ss (1), Lb.B1, Qs (1), Ok);
      end if;
      if S2 > 0 then
         Decode_Init (Ss (2), Lb.B2, Qs (2), Ok);
      end if;
      if S3 > 0 then
         Decode_Init (Ss (3), Lb.B3, Qs (3), Ok);
      end if;
      if S4 > 0 then
         Decode_Init (Ss (4), Lb.B4, Qs (4), Ok);
      end if;
      if S5 > 0 then
         Decode_Init (Ss (5), Lb.B5, Qs (5), Ok);
      end if;
      if S6 > 0 then
         Decode_Init (Ss (6), Lb.B6, Qs (6), Ok);
      end if;
      if S7 > 0 then
         Decode_Init (Ss (7), Lb.B7, Qs (7), Ok);
      end if;
      if S8 > 0 then
         Decode_Init (Ss (8), Lb.B8, Qs (8), Ok);
      end if;
      if S9 > 0 then
         Decode_Init (Ss (9), Lb.B9, Qs (9), Ok);
      end if;
      if not Ok then
         return;
      end if;
      --  Extra layer streams from the File image directly.
      L := 10;
      for I in 1 .. N_Items - 1 loop
         declare
            Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
         begin
            case Item.Item_Type is
               when 11 | 12 =>
                  if L > Max_Layers - 1 then
                     Ok := False;
                     exit;
                  end if;
                  Off := Framing.Layer_Offset (Sizes, L, Data_At);
                  if Sizes (L) > 0 then
                     Have (File, Off, 4, Ok);
                     if not Ok then
                        return;
                     end if;
                     P_Rgb := Off;
                     Decode_Init (S_Rgb, File, P_Rgb, Ok);
                     if not Ok then
                        return;
                     end if;
                     Have_Rgb := True;
                  end if;
                  L := L + 1;
                  if Item.Item_Type = 12 then
                     if L > Max_Layers - 1 then
                        Ok := False;
                        exit;
                     end if;
                     Off := Framing.Layer_Offset (Sizes, L, Data_At);
                     if Sizes (L) > 0 then
                        Have (File, Off, 4, Ok);
                        if not Ok then
                           return;
                        end if;
                        P_Nir := Off;
                        Decode_Init (S_Nir, File, P_Nir, Ok);
                        if not Ok then
                           return;
                        end if;
                        Have_Nir := True;
                     end if;
                     L := L + 1;
                  end if;
               when 13 =>
                  if L > Max_Layers - 1 then
                     Ok := False;
                     exit;
                  end if;
                  Off := Framing.Layer_Offset (Sizes, L, Data_At);
                  if Sizes (L) > 0 then
                     Have (File, Off, 4, Ok);
                     if not Ok then
                        return;
                     end if;
                     P_W := Off;
                     Decode_Init (S_W, File, P_W, Ok);
                     if not Ok then
                        return;
                     end if;
                     Have_W := True;
                  end if;
                  L := L + 1;
               when 14 =>
                  for J in 1 .. Byte_N loop
                     if L > Max_Layers - 1 then
                        Ok := False;
                        exit;
                     end if;
                     Off := Framing.Layer_Offset (Sizes, L, Data_At);
                     Offs_B (J) := Off;
                     --  Empty byte layers read as the lead item;
                     --  leave their streams unprimed.
                     if Sizes (L) > 0 then
                        Have (File, Off, 4, Ok);
                        if not Ok then
                           return;
                        end if;
                        Decode_Init (Ss_B (J), File, Off, Ok);
                        if not Ok then
                           return;
                        end if;
                        Ps_B (J) := Off;
                     end if;
                     L := L + 1;
                  end loop;
               when others =>
                  Ok := False;
                  return;
            end case;
            exit when not Ok;
         end;
      end loop;
      --  Emit the lead record verbatim.
      Have (File, FPos, Rec_Len, Ok);
      if not Ok then
         return;
      end if;
      Rec (0 .. Rec_Len - 1) := File (FPos .. FPos + Rec_Len - 1);
      Emit (Points, Cursor, Rec (0 .. Rec_Len - 1), Ok);
      if not Ok then
         return;
      end if;
      --  Compressed followers. V_* reset to the lead each round;
      --  absent layers keep the lead item's bytes.
      while Ok and then K < Count loop
         P6 := P6_First;
         V_Rgb := F_Rgb;
         V_Nir := F_Nir;
         V_Wave := F_Wave;
         V_Bytes (1 .. Byte_N) := TB (1 .. Byte_N);
         Point14.Decode_Point (C14, Ss, Lb, Qs, Present, P6_First,
                               P6, Ok);
         exit when not Ok;
          --  R1 12.2/14.2 with the LASreadPoint/LASwritePoint quirk:
          --  both declare a fresh "U32 context = 0" per point and the
          --  POINT14 item only assigns it when the scanner channel
          --  changed. Followers therefore see the new channel on a
          --  change and 0 otherwise -- not the raw channel.
          Ctx_Used :=
            (if Natural
               (Las_Spot.Point_Format_6.Scanner_Channel (P6)) /=
               Natural
                 (Las_Spot.Point_Format_6.Scanner_Channel (P6_First))
             then Natural
               (Las_Spot.Point_Format_6.Scanner_Channel (P6))
             else 0);
          if Ctx_Used > 3 then
             Ok := False;
             return;
          end if;
          if Has_Rgb14 and Have_Rgb then
            Rgb14.Decode_Next (CRgb, Ctx_Used, S_Rgb, File, P_Rgb,
                               V_Rgb, Ok);
            exit when not Ok;
         end if;
         if Has_Nir and Have_Nir then
            RgbNir14.Decode_Next (CRgbNir, Ctx_Used, S_Rgb, S_Nir,
                                  File, File, P_Rgb, P_Nir,
                                  V_Rgb, V_Nir, Ok);
            exit when not Ok;
         end if;
          if Has_Wave14 and Have_W then
             Wave14.Decode_Next (CW14, Ctx_Used, S_W, File, P_W,
                                 V_Wave, Ok);
             exit when not Ok;
          end if;
         if Byte_N > 0 then
            Byte14.Decode_Layered (CB14, Ctx_Used, Ss_B, File, Offs_B,
                                   Ps_B, V_Bytes (1 .. Byte_N), Ok);
            exit when not Ok;
         end if;
         --  Rebuild the flat record from the lead image, then
         --  each decoded item at its VLR-order offset.
         Rec (0 .. Rec_Len - 1) := File (FPos .. FPos + Rec_Len - 1);
         Las_Spot.Point_Format_6.Serialize (P6, T30);
         Rec (0 .. 29) := T30;
         Off := 30;
         for I in 1 .. N_Items - 1 loop
            declare
               Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
            begin
               case Item.Item_Type is
                  when 11 =>
                     if Off > Rec_Len - 6 then
                        Ok := False;
                        exit;
                     end if;
                     Put_U16 (T6, 0, V_Rgb.Red);
                     Put_U16 (T6, 2, V_Rgb.Green);
                     Put_U16 (T6, 4, V_Rgb.Blue);
                     Rec (Off .. Off + 5) := T6;
                     Off := Off + 6;
                  when 12 =>
                     if Off > Rec_Len - 8 then
                        Ok := False;
                        exit;
                     end if;
                     Put_U16 (T6, 0, V_Rgb.Red);
                     Put_U16 (T6, 2, V_Rgb.Green);
                     Put_U16 (T6, 4, V_Rgb.Blue);
                     Rec (Off .. Off + 5) := T6;
                     Put_U16 (T2, 0, V_Nir);
                     Rec (Off + 6 .. Off + 7) := T2;
                     Off := Off + 8;
                  when 13 =>
                     if Off > Rec_Len - 29 then
                        Ok := False;
                        exit;
                     end if;
                     T29 := [others => 0];
                     Las_Spot.Wave_Packet.Serialize (V_Wave, T29);
                     Rec (Off .. Off + 28) := T29;
                     Off := Off + 29;
                  when 14 =>
                     if Off > Rec_Len - Byte_N then
                        Ok := False;
                        exit;
                     end if;
                     for J in 1 .. Byte_N loop
                        Rec (Off + J - 1) := V_Bytes (J);
                     end loop;
                     Off := Off + Byte_N;
                  when others =>
                     Ok := False;
                     exit;
               end case;
            end;
            exit when not Ok;
         end loop;
         exit when not Ok;
         Emit (Points, Cursor, Rec (0 .. Rec_Len - 1), Ok);
         P6_First := P6;
         F_Rgb := V_Rgb;
         F_Nir := V_Nir;
         F_Wave := V_Wave;
         TB (1 .. Byte_N) := V_Bytes (1 .. Byte_N);
         K := K + 1;
      end loop;
      end;
   end Decode_Chunk_610;

   procedure Build_Config
     (Vlr : Byte_Buffer; Format : Natural; Rec_Len : Natural;
      V_Chunk_Size : Unsigned_32; Compressor : Unsigned_16;
      Config : out Chunk_Config; Ok : in out Boolean)
   is
      C  : Chunk_Config;
      EB : Natural range 0 .. Max_Rec := 0;
      Off : Natural range 0 .. Max_Rec := 0;
   begin
      C.Format := Format;
      C.Rec_Len := Rec_Len;
      C.V_Chunk_Size := V_Chunk_Size;
      C.Compressor := Compressor;
      C.For_14 := Format >= 6;
      C.Chunked := Compressor /= No_Compression
        and then Compressor /= Pointwise;
      C.Adaptive := V_Chunk_Size = Adaptive_Zero
        or else V_Chunk_Size = Adaptive_Max;
      C.N_Items := 0;
      C.Has_Gps := False;
      C.Has_Rgb := False;
      C.Has_Wave := False;
      C.Has_Rgb14 := False;
      C.Has_Nir := False;
      C.Has_Wave14 := False;
      C.Byte_N := 0;
      C.Byte_Off := 0;

      if not Ok then
         Config := C;
         return;
      end if;

      if not Compressor_Valid_For_Format
        (Compressor, Unsigned_8 (Format))
      then
         Ok := False;
         Config := C;
         return;
      end if;

      --  Raw LAS needs no LAZ item list.
      if Compressor = No_Compression then
         Config := C;
         return;
      end if;

      if not Special_Vlr.Payload_Complete (Vlr'Length) then
         Ok := False;
         Config := C;
         return;
      end if;
      C.N_Items := Special_Vlr.Item_Count (Vlr'Length);
      if C.N_Items = 0 then
         Ok := False;
         Config := C;
         return;
      end if;

      for I in 0 .. C.N_Items - 1 loop
         declare
            Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
         begin
            if not Item_Size_Ok (Item) then
               Ok := False;
               Config := C;
         return;
            end if;
            if Item.Item_Version
              /= Expected_Item_Version (Item.Item_Type, Compressor)
            then
               Ok := False;
               Config := C;
         return;
            end if;
            if I = 0 then
               if (if C.For_14 then Item.Item_Type /= 10
                   else Item.Item_Type /= 6)
               then
                  Ok := False;
                  Config := C;
         return;
               end if;
            elsif not C.For_14 then
               case Item.Item_Type is
                  when 7 =>
                     if C.Has_Gps then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Gps := True;
                     Add_Field (EB, 8, Ok);
                  when 8 =>
                     if C.Has_Rgb then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Rgb := True;
                     Add_Field (EB, 6, Ok);
                  when 9 =>
                     if C.Has_Wave then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Wave := True;
                     Add_Field (EB, 29, Ok);
                  when 0 =>
                     if C.Byte_N > 0 then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Byte_N := Natural (Item.Item_Size);
                     Add_Field (EB, C.Byte_N, Ok);
                  when others =>
                     Ok := False;
                     Config := C;
         return;
               end case;
            else
               case Item.Item_Type is
                  when 11 =>
                     if C.Has_Rgb14 or C.Has_Nir then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Rgb14 := True;
                     Add_Field (EB, 6, Ok);
                  when 12 =>
                     if C.Has_Rgb14 or C.Has_Nir then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Nir := True;
                     Add_Field (EB, 8, Ok);
                  when 13 =>
                     if C.Has_Wave14 then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Has_Wave14 := True;
                     Add_Field (EB, 29, Ok);
                  when 14 =>
                     if C.Byte_N > 0 then
                        Ok := False;
                        Config := C;
         return;
                     end if;
                     C.Byte_N := Natural (Item.Item_Size);
                     Add_Field (EB, C.Byte_N, Ok);
                  when others =>
                     Ok := False;
                     Config := C;
         return;
               end case;
            end if;
         end;
         exit when not Ok;
      end loop;
      if not Ok then
         Config := C;
         return;
      end if;

      if C.Byte_N > Max_Extra then
         Ok := False;
         Config := C;
         return;
      end if;
      if not C.For_14 then
         if C.Has_Gps /= (Format in 1 | 3 | 4 | 5)
           or else C.Has_Rgb /= (Format in 2 | 3 | 5)
           or else C.Has_Wave /= (Format in 4 | 5)
         then
            Ok := False;
            Config := C;
            return;
         end if;
      else
         if (Format = 7 and not C.Has_Rgb14)
           or else (Format = 8 and not C.Has_Nir)
           or else (Format = 9
                    and (not C.Has_Wave14
                         or C.Has_Rgb14 or C.Has_Nir))
           or else (Format = 10
                    and (not C.Has_Nir or not C.Has_Wave14))
         then
            Ok := False;
            Config := C;
            return;
         end if;
      end if;
      if Base_Rec_Len (Format) + EB /= Rec_Len then
         Ok := False;
         Config := C;
         return;
      end if;
      if C.Byte_N > 0 then
         Off := 0;
         for I in 0 .. C.N_Items - 1 loop
            declare
               Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
            begin
               if (if C.For_14 then Item.Item_Type = 14
                   else Item.Item_Type = 0)
               then
                  C.Byte_Off := Off;
               end if;
               Add_Field (Off, Natural (Item.Item_Size), Ok);
            end;
         end loop;
      end if;
      if not Chunking_Valid_For_Format
        (V_Chunk_Size, Unsigned_8 (Format))
      then
         Ok := False;
         Config := C;
         return;
      end if;
      Config := C;
   end Build_Config;

   procedure Decode_Chunk
     (Vlr : Byte_Buffer; Config : Chunk_Config; File : Byte_Buffer;
      FPos : Natural; Count : Unsigned_64;
      Points : out Byte_Buffer; Got : out Unsigned_64;
      Ok : in out Boolean)
   is
      Cursor : Natural := 0;
   begin
      Got := 0;
      for I in Points'Range loop
         Points (I) := 0;
      end loop;
      if not Ok then
         return;
      end if;
      --  The chunk decoders add FPos to payload offsets and index Rec
      --  with them; reject geometry that could overflow Natural.
      if FPos > Natural'Last - Max_Chunk_Payload
        or else Config.Rec_Len > Max_Rec
        or else (if Config.For_14
                 then Config.Rec_Len < 30
                 else Config.Rec_Len < 20)
        or else Config.Byte_N > Max_Extra
        or else Config.Byte_N > Config.Rec_Len
        or else Config.N_Items = 0
        or else (Config.Byte_N > 0 and then Config.N_Items < 2)
      then
         Ok := False;
         return;
      end if;
      if Config.N_Items > Special_Vlr.Item_Count (Vlr'Length)
        or else (Config.Has_Gps and then Config.N_Items < 2)
        or else (Config.Has_Rgb
                 and then Config.N_Items <
                   (if Config.Format = 2 then 2 else 3))
      then
         Ok := False;
         return;
      end if;
      if Config.For_14 then
         Decode_Chunk_610
           (Vlr, File, FPos, Count, Config.Format, Config.Rec_Len,
            Config.N_Items, Config.Has_Rgb14, Config.Has_Nir,
            Config.Has_Wave14, Config.Byte_N, Points, Cursor, Ok);
      else
         Decode_Chunk_05
           (Vlr, File, FPos, Count, Config.Format, Config.Rec_Len,
            Config.N_Items, Config.Has_Gps, Config.Has_Rgb,
            Config.Has_Wave, Config.Byte_N, Config.Byte_Off,
            Points, Cursor, Ok);
      end if;
      if not Ok then
         return;
      end if;
      Got := Count;
   end Decode_Chunk;

   procedure Decode_Points
     (Vlr : Byte_Buffer; File : Byte_Buffer;
      Points_At : Natural; Table_Pos : Natural;
      Total : Unsigned_64; Format : Natural; Rec_Len : Natural;
      V_Chunk_Size : Unsigned_32; Compressor : Unsigned_16;
       Points : out Byte_Buffer; Got : out Unsigned_64;
       Ok : in out Boolean)
   is
      N_Items    : Natural := 0;
      For_14     : Boolean := False;
      Has_Gps    : Boolean := False;
      Has_Rgb    : Boolean := False;
      Has_Wave   : Boolean := False;
      Has_Rgb14  : Boolean := False;
      Has_Nir    : Boolean := False;
      Has_Wave14 : Boolean := False;
      Byte_N     : Natural := 0;
      Byte_Off   : Natural := 0;
       EB         : Natural range 0 .. Max_Rec := 0;
       Off        : Natural range 0 .. Max_Rec := 0;
       Chunked    : Boolean := False;
       Adaptive   : Boolean := False;
      Out_At     : Natural := 0;
      Done       : Unsigned_64 := 0;
      Tabs       : Chunks.Chunk_Array (0 .. Max_Chunks - 1);
      Num        : Natural := 0;
      First      : Unsigned_64 := 0;
      FPos       : Natural := 0;
      Cnt        : Unsigned_64 := 0;
      Need       : Natural := 0;
   begin
      Got := 0;
      for I in Points'Range loop
         Points (I) := 0;
      end loop;
      if not Ok then
         return;
      end if;
      if not Compressor_Valid_For_Format
        (Compressor, Unsigned_8 (Format))
      then
         Ok := False;
         return;
      end if;
      For_14 := Format >= 6;
      --  Raw LAS pass-through: the point block is flat records.
      if Compressor = No_Compression then
         if Total > Unsigned_64 (Natural'Last) then
            Ok := False;
            return;
         end if;
         Need := Natural (Total);
         if Need > Natural'Last / Rec_Len then
            Ok := False;
            return;
         end if;
         Need := Need * Rec_Len;
         if Need > 0 and then Need - 1 > Points'Last then
            Ok := False;
            return;
         end if;
         if Need > 0 then
            if Points_At > Natural'Last - Need then
               Ok := False;
               return;
            end if;
            Have (File, Points_At, Need, Ok);
            if not Ok then
               return;
            end if;
            Points (0 .. Need - 1) :=
              File (Points_At .. Points_At + Need - 1);
         end if;
         Got := Total;
         return;
      end if;
      if not Special_Vlr.Payload_Complete (Vlr'Length) then
         Ok := False;
         return;
      end if;
      N_Items := Special_Vlr.Item_Count (Vlr'Length);
      if N_Items = 0 then
         Ok := False;
         return;
      end if;
      --  Validate the item list and map the extras.
      for I in 0 .. N_Items - 1 loop
         declare
            Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
         begin
            if not Item_Size_Ok (Item) then
               Ok := False;
               return;
            end if;
            if Item.Item_Version
              /= Expected_Item_Version (Item.Item_Type, Compressor)
            then
               Ok := False;
               return;
            end if;
            if I = 0 then
               if (if For_14 then Item.Item_Type /= 10
                   else Item.Item_Type /= 6)
               then
                  Ok := False;
                  return;
               end if;
            elsif not For_14 then
               case Item.Item_Type is
                  when 7 =>
                     if Has_Gps then
                        Ok := False;
                        return;
                     end if;
                     Has_Gps := True;
                     Add_Field (EB, 8, Ok);
                  when 8 =>
                     if Has_Rgb then
                        Ok := False;
                        return;
                     end if;
                     Has_Rgb := True;
                     Add_Field (EB, 6, Ok);
                  when 9 =>
                     if Has_Wave then
                        Ok := False;
                        return;
                     end if;
                     Has_Wave := True;
                     Add_Field (EB, 29, Ok);
                  when 0 =>
                     if Byte_N > 0 then
                        Ok := False;
                        return;
                     end if;
                     Byte_N := Natural (Item.Item_Size);
                     Add_Field (EB, Byte_N, Ok);
                  when others =>
                     Ok := False;
                     return;
               end case;
            else
               case Item.Item_Type is
                  when 11 =>
                     if Has_Rgb14 or Has_Nir then
                        Ok := False;
                        return;
                     end if;
                     Has_Rgb14 := True;
                     Add_Field (EB, 6, Ok);
                  when 12 =>
                     if Has_Rgb14 or Has_Nir then
                        Ok := False;
                        return;
                     end if;
                     Has_Nir := True;
                     Add_Field (EB, 8, Ok);
                  when 13 =>
                     if Has_Wave14 then
                        Ok := False;
                        return;
                     end if;
                     Has_Wave14 := True;
                     Add_Field (EB, 29, Ok);
                  when 14 =>
                     if Byte_N > 0 then
                        Ok := False;
                        return;
                     end if;
                     Byte_N := Natural (Item.Item_Size);
                     Add_Field (EB, Byte_N, Ok);
                  when others =>
                     Ok := False;
                     return;
               end case;
            end if;
         end;
         exit when not Ok;
      end loop;
      if not Ok then
         return;
      end if;
      if Byte_N > Max_Extra then
         Ok := False;
         return;
      end if;
      --  Extras must match the format and the record length.
      if not For_14 then
         if Has_Gps /= (Format in 1 | 3 | 4 | 5)
           or else Has_Rgb /= (Format in 2 | 3 | 5)
           or else Has_Wave /= (Format in 4 | 5)
         then
            Ok := False;
            return;
         end if;
      else
         if (Format = 7 and not Has_Rgb14)
           or else (Format = 8 and not Has_Nir)
           or else (Format = 9
                    and (not Has_Wave14 or Has_Rgb14 or Has_Nir))
           or else (Format = 10
                    and (not Has_Nir or not Has_Wave14))
         then
            Ok := False;
            return;
         end if;
      end if;
      if Base_Rec_Len (Format) + EB /= Rec_Len then
         Ok := False;
         return;
      end if;
      --  Byte item offset inside the first record.
      if Byte_N > 0 then
         Off := 0;
         for I in 0 .. N_Items - 1 loop
            declare
               Item : constant Special_Vlr.Item := Get_Item (Vlr, I);
            begin
               if (if For_14 then Item.Item_Type = 14
                   else Item.Item_Type = 0)
               then
                  Byte_Off := Off;
               end if;
               Add_Field (Off, Natural (Item.Item_Size), Ok);
            end;
         end loop;
      end if;
       Chunked := Compressor /= Pointwise;
       Adaptive := V_Chunk_Size = Adaptive_Zero
         or else V_Chunk_Size = Adaptive_Max;
       if not Chunking_Valid_For_Format
         (V_Chunk_Size, Unsigned_8 (Format))
       then
          Ok := False;
          return;
       end if;
      if Chunked and Total = 0 then
          --  Header claims no points; still validate the (empty)
          --  chunk table so corrupt files cannot hide here.
          Chunks.Decode_Chunk_Table
            (File, Table_Pos, Adaptive,
             Tabs, Num, Ok);
         if not Ok then
            return;
         end if;
         if Num /= 0 then
            Ok := False;
            return;
         end if;
         return;
      end if;
      --  The local chunk decoders rely on these geometry facts.
      if Points_At > Natural'Last - Max_Chunk_Payload
        or else Rec_Len > Max_Rec
        or else (if For_14 then Rec_Len < 30 else Rec_Len < 20)
        or else Byte_N > Max_Extra
        or else Byte_N > Rec_Len
        or else N_Items = 0
        or else (Byte_N > 0 and then N_Items < 2)
        or else N_Items > Special_Vlr.Item_Count (Vlr'Length)
        or else (Has_Gps and then N_Items < 2)
        or else (Has_Rgb
                 and then N_Items < (if Format = 2 then 2 else 3))
      then
         Ok := False;
         return;
      end if;
      if not Chunked then
         if Total = 0 then
            return;
         end if;
         if not For_14 then
            Decode_Chunk_05
              (Vlr, File, Points_At, Total, Format, Rec_Len, N_Items,
               Has_Gps, Has_Rgb, Has_Wave, Byte_N, Byte_Off,
               Points, Out_At, Ok);
         else
            Decode_Chunk_610
              (Vlr, File, Points_At, Total, Format, Rec_Len, N_Items,
               Has_Rgb14, Has_Nir, Has_Wave14, Byte_N,
               Points, Out_At, Ok);
         end if;
         if not Ok then
            return;
         end if;
         Got := Total;
         return;
      end if;
       --  Chunked: table first, then one decode per chunk.
       Chunks.Decode_Chunk_Table
         (File, Table_Pos, Adaptive,
          Tabs, Num, Ok);
      if not Ok then
         return;
      end if;
      if Num = 0 then
         Ok := False;
         return;
      end if;
      First := Chunks.First_Chunk_Offset (U64 (Points_At), True);
      if First > U64 (Natural'Last) then
         Ok := False;
         return;
      end if;
      for I in 0 .. Num - 1 loop
          --  Adaptive layered tables store per-chunk counts;
          --  non-adaptive tables store zero counts, so fall back to
          --  the global chunk size exactly like pointwise-chunked.
          if Compressor = Layered_Chunked
            and then Tabs (I).Count > 0
          then
             Cnt := U64 (Tabs (I).Count);
          elsif I < Num - 1 then
            Cnt := U64 (V_Chunk_Size);
         else
            if U64 (V_Chunk_Size) = 0 then
               Ok := False;
               return;
            end if;
            if Done >= Total
              or else Total - Done > U64 (V_Chunk_Size)
            then
               Ok := False;
               return;
            end if;
            Cnt := Total - Done;
         end if;
         if Cnt = 0 then
            Ok := False;
            return;
         end if;
         --  Unsigned_64 is modular, so check Cnt first: only then
         --  is Total - Cnt exact.
         if Cnt > Total or else Done > Total - Cnt then
            Ok := False;
            return;
         end if;
         declare
            Off_U : constant Unsigned_64 :=
              Chunks.Chunk_Offset (First, Tabs (0 .. Num - 1), I);
         begin
            if Off_U > U64 (Natural'Last) then
               Ok := False;
               return;
            end if;
            FPos := Natural (Off_U);
         end;
         if FPos > Natural'Last - Max_Chunk_Payload
           or else Rec_Len > Max_Rec
           or else (if For_14 then Rec_Len < 30 else Rec_Len < 20)
           or else Byte_N > Max_Extra
           or else Byte_N > Rec_Len
           or else N_Items = 0
           or else (Byte_N > 0 and then N_Items < 2)
           or else N_Items > Special_Vlr.Item_Count (Vlr'Length)
           or else (Has_Gps and then N_Items < 2)
           or else (Has_Rgb
                    and then N_Items < (if Format = 2 then 2 else 3))
         then
            Ok := False;
            return;
         end if;
         if not For_14 then
            Decode_Chunk_05
              (Vlr, File, FPos, Cnt, Format, Rec_Len, N_Items,
               Has_Gps, Has_Rgb, Has_Wave, Byte_N, Byte_Off,
               Points, Out_At, Ok);
         else
            Decode_Chunk_610
              (Vlr, File, FPos, Cnt, Format, Rec_Len, N_Items,
               Has_Rgb14, Has_Nir, Has_Wave14, Byte_N,
               Points, Out_At, Ok);
         end if;
         if not Ok then
            return;
         end if;
         Done := Done + Cnt;
      end loop;
      if Done /= Total then
         Ok := False;
         return;
      end if;
      Got := Total;
   end Decode_Points;

end Laz_Spot.Assembly;
