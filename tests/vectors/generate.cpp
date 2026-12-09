#include <cstdio>
#include <cstring>
#include <cstdint>
#include <string>
#include "laszip_api.h"

static const int base_len[11] = {20,28,26,34,57,63,30,36,38,59,67};
static void put_u64(unsigned char* p, uint64_t v) { memcpy(p,&v,8); }
static void put_u32(unsigned char* p, uint32_t v) { memcpy(p,&v,4); }
static void put_f32(unsigned char* p, float v) { memcpy(p,&v,4); }

static void fill_point(laszip_point* p, int fmt, int i) {
  memset(p,0,sizeof(*p));
  p->intensity=(laszip_U16)((i*17)%65535);
  p->scan_direction_flag=(laszip_U8)(i%2);
  p->edge_of_flight_line=(laszip_U8)((i+1)%2);
  p->user_data=(laszip_U8)((i*5)%256);
  p->point_source_ID=(laszip_U16)((i*7)%65535);
  if (fmt < 6) {
    p->return_number=(laszip_U8)((i%3)+1);
    p->number_of_returns=(laszip_U8)((i%4)+1);
    p->classification=(laszip_U8)((i*3)%31);
    p->scan_angle_rank=(laszip_I8)((i%20)-10);
  } else {
    p->extended_point_type=1;
    p->extended_scanner_channel=(laszip_U8)(i%4);
    p->extended_return_number=(laszip_U8)((i%3)+1);
    p->extended_number_of_returns=(laszip_U8)((i%4)+1);
    p->extended_classification=(laszip_U8)((i*3)%31);
    p->extended_classification_flags=(laszip_U8)(i%16);
    p->extended_scan_angle=(laszip_I16)((i*137)%3000-1500);
    p->return_number=p->extended_return_number;
    p->number_of_returns=p->extended_number_of_returns;
    p->classification=(laszip_U8)(p->extended_classification & 31);
    p->synthetic_flag=(laszip_U8)(i%2);
    p->keypoint_flag=(laszip_U8)((i>>1)%2);
    p->withheld_flag=(laszip_U8)((i>>2)%2);
  }
  if (fmt==1||fmt==3||fmt==4||fmt==5||fmt>=6) p->gps_time=1.0e9+0.25*i;
  if (fmt==2||fmt==3||fmt==5||fmt==7||fmt==8||fmt==10) {
    p->rgb[0]=(laszip_U16)((i*1000)%65535);
    p->rgb[1]=(laszip_U16)((i*2000)%65535);
    p->rgb[2]=(laszip_U16)((i*3000)%65535);
  }
  if (fmt==8||fmt==10) p->rgb[3]=(laszip_U16)((i*4000)%65535);
  if (fmt==4||fmt==5||fmt==9||fmt==10) {
    unsigned char* q=p->wave_packet;
    q[0]=(unsigned char)(i%10);
    put_u64(q+1,(uint64_t)(i*100));
    put_u32(q+9,(uint32_t)(i*10));
    put_f32(q+13,(float)(i/100.0));
    put_f32(q+17,(float)(i*0.01));
    put_f32(q+21,(float)(i*0.02));
    put_f32(q+25,(float)(i*0.03));
  }
}

static int write_file(int fmt, int n, const std::string& path, int compress, int chunk) {
  laszip_POINTER w;
  if (laszip_create(&w)) return 3;
  laszip_header* h;
  if (laszip_get_header_pointer(w,&h)) return 3;
  memset(h,0,sizeof(*h));
  h->version_major=1; h->version_minor=4;
  strncpy(h->system_identifier,"laz_spot vectors",32);
  strncpy(h->generating_software,"LASzip 3.4 reference",32);
  h->file_creation_day=1; h->file_creation_year=2026;
  h->header_size=375; h->offset_to_point_data=375;
  h->number_of_variable_length_records=0;
  h->point_data_format=(laszip_U8)fmt;
  h->point_data_record_length=(laszip_U16)base_len[fmt];
  h->number_of_point_records=(fmt<6)?(laszip_U32)n:0;
  h->extended_number_of_point_records=(laszip_U64)n;
  h->global_encoding=1;
  h->x_scale_factor=0.01; h->y_scale_factor=0.01; h->z_scale_factor=0.01;
  h->x_offset=1000.0; h->y_offset=2000.0; h->z_offset=-50.0;
  h->min_x=1000.0; h->max_x=1000.0+0.37*n;
  h->min_y=2000.0; h->max_y=2000.0+0.11*n;
  h->min_z=-50.0; h->max_z=-50.0+0.23*n;
  for (int j=0;j<15;j++) h->extended_number_of_points_by_return[j]=0;
  if (laszip_set_header(w,h)) return 4;
  if (compress && laszip_set_chunk_size(w,chunk)) return 4;
  if (laszip_open_writer(w,path.c_str(),compress)) return 5;
  laszip_point* p;
  if (laszip_get_point_pointer(w,&p)) return 5;
  for (int i=0;i<n;i++) {
    double c[3] = {1000.0+0.37*i, 2000.0+0.11*i, -50.0+0.23*i};
    if (laszip_set_coordinates(w,c)) return 6;
    fill_point(p,fmt,i);
    if (laszip_write_point(w)) { char* e=0; laszip_get_error(w,&e); fprintf(stderr,"write %s: %s\n",path.c_str(),e?e:"?"); return 7; }
  }
  if (laszip_close_writer(w)) return 8;
  if (laszip_destroy(w)) return 9;
  return 0;
}

int main(int argc, char** argv) {
  if (argc != 5) { fprintf(stderr,"usage: gen FORMAT N CHUNK OUTBASE\n"); return 2; }
  int fmt=atoi(argv[1]); int n=atoi(argv[2]); int chunk=atoi(argv[3]); std::string base=argv[4];
  if (fmt<0||fmt>10||n<=0||chunk<=0) return 2;
  if (laszip_load_dll()) { fprintf(stderr,"load dll failed\n"); return 3; }
  int r=write_file(fmt,n,base+".laz",1,chunk); if(r) return r;
  r=write_file(fmt,n,base+".las",0,chunk); if(r) return r;
  return 0;
}
