/*
 * packed.c -- the rows of Willi V, four sums in one 32-bit number, beside the same sums in whole numbers.
 *
 *   cc -O2 -I ../../willi/c tools/packed.c -o packed && ./packed
 *
 * Boards are 2 to 31 rows drawn at random, a move is one row exchanged for another. They are not chess positions.
 * Only the first 64 of the 96 sums are tried; the other 32 are packed in the same way.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
typedef uint32_t u32; 
#define NET_KNOWS_PARTS
#define NET_KNOWS_TAILS
#define NET_KNOWS_MORE
#include "net_weights.h"
#define NET_ROWS
static const u32 in[768][16]={
#include "net_weights.h"
};
static const u32 start[24]={NET_START};
static int un(u32 w,int*x){for(int k=3;k>=0;k--){x[k]=(int)((w&255)^128)-128;w=(w-(u32)x[k])>>8;}return 0;}
int main(void){
 static int w[768][64]; long mism_in=0,seen_in=0,out=0,diff_out=0,neigh=0,interm=0,steps=0,roundtrip=0;
 for(int r=0;r<768;r++)for(int i=0;i<16;i++){un(in[r][i],&w[r][4*i]);u32 p=0;for(int k=0;k<4;k++)p=(p<<8)+(u32)w[r][4*i+k];roundtrip+=p!=in[r][i];}
 srand(1);
 for(int g=0;g<200000;g++){int n=2+rand()%30,row[32];u32 t[16];int s[64];
  for(int i=0;i<16;i++){t[i]=start[i];for(int k=0;k<4;k++)s[4*i+k]=start[i]>>(24-8*k)&255;}
  for(int j=0;j<n;j++){row[j]=rand()%768;for(int i=0;i<16;i++)t[i]+=in[row[j]][i];for(int k=0;k<64;k++)s[k]+=w[row[j]][k];}
  for(int m=0;m<20;m++){int j=rand()%n,o=row[j],c=rand()%768;row[j]=c;steps++;
   for(int i=0;i<16;i++){int mid=0;for(int k=0;k<4;k++){int a=s[4*i+k]+w[c][4*i+k];if(a<0||a>255)mid=1;s[4*i+k]=a-w[o][4*i+k];}
    t[i]=t[i]+in[c][i]-in[o][i];
    int bad=0;for(int k=0;k<4;k++)if(s[4*i+k]<0||s[4*i+k]>255)bad=1;
    int d=0,d2=0;for(int k=0;k<4;k++){int b=t[i]>>(24-8*k)&255;if(b!=s[4*i+k]){d=1;if(s[4*i+k]>=0&&s[4*i+k]<=255)d2=1;}}
    if(!bad){seen_in++;mism_in+=d;interm+=mid;}else{out++;diff_out+=d;neigh+=d2;}}}}
 printf("rows repacked wrong %ld; updates %ld; words with all four sums inside %ld, of these wrong %ld, of these with a sum outside on the way %ld; words with a sum outside %ld, wrong %ld, a neighbour inside but wrong %ld\n",roundtrip,steps,seen_in,mism_in,interm,out,diff_out,neigh);
 return 0;}
