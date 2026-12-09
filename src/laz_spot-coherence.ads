--  File-level LAZ coherence checks.  This is the validation layer
--  used by the `laz_validate` example: it checks header/VLR
--  consistency, compressor/chunking rules, chunk-table geometry,
--  per-chunk sizes and counts, and the layered table inside each
--  PDRF 6-10 chunk.  It does not decode point fields.
package Laz_Spot.Coherence
  with SPARK_Mode => Off
is
   type Report is record
      Header_Ok     : Boolean := False;
      Vlr_Ok        : Boolean := False;
      Compressor_Ok : Boolean := False;
      Chunking_Ok   : Boolean := False;
      Table_Ok      : Boolean := False;
      Sizes_Ok      : Boolean := False;
      Counts_Ok     : Boolean := False;
      Layers_Ok     : Boolean := False;
   end record;

   Unchecked : constant Report :=
     (Header_Ok => False, Vlr_Ok => False, Compressor_Ok => False,
      Chunking_Ok => False, Table_Ok => False, Sizes_Ok => False,
      Counts_Ok => False, Layers_Ok => False);

   function Is_Valid (R : Report) return Boolean is
     (R.Header_Ok and R.Vlr_Ok and R.Compressor_Ok
      and R.Chunking_Ok and R.Table_Ok and R.Sizes_Ok
      and R.Counts_Ok and R.Layers_Ok);

   --  Run all checks.  Ok is False only when the public header
   --  cannot be read; a readable but incoherent file returns
   --  Ok = True with one or more report flags False.
   procedure Check
     (Path : String; R : out Report; Ok : in out Boolean);

end Laz_Spot.Coherence;
