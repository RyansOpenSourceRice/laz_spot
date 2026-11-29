--  laz_spot root: LAZ 1.4 decompression layer on Las_Spot.
--  LAS structures (header, VLRs, points, validation) live in the
--  sibling las_spot crate; this crate only decodes LAZ specifics.
package Laz_Spot
  with SPARK_Mode => On
is
end Laz_Spot;
