package com.projectcp.api;

import java.util.*;

/** 원화에서 분석한 지면/장애물 폴리곤과 장비 점유 사각형의 정확한 포함 판정. */
final class TerrainMask {
    private TerrainMask() {}
    static double[] point(Object p) {var a=(List<?>)p;return new double[]{((Number)a.get(0)).doubleValue(),((Number)a.get(1)).doubleValue()};}
    static double cross(double[] a,double[] b,double[] c){return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);}
    static boolean crosses(double[] a,double[] b,double[] c,double[] d){return cross(a,b,c)*cross(a,b,d)<-1e-6&&cross(c,d,a)*cross(c,d,b)<-1e-6;}
    static boolean inside(double[] p,List<?> polygon) {
        boolean result=false;
        for(int i=0,j=polygon.size()-1;i<polygon.size();j=i++) {
            var a=point(polygon.get(j));var b=point(polygon.get(i));
            if(Math.abs(cross(a,b,p))<1e-6&&p[0]>=Math.min(a[0],b[0])-1e-6&&p[0]<=Math.max(a[0],b[0])+1e-6&&p[1]>=Math.min(a[1],b[1])-1e-6&&p[1]<=Math.max(a[1],b[1])+1e-6)return true;
            if((a[1]>p[1])!=(b[1]>p[1])&&p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0])result=!result;
        }
        return result;
    }
    @SuppressWarnings("unchecked") static String reason(Map<String,Object> area,double x,double z,double hx,double hz) {
        if(!(area.get("ground_polygon") instanceof List<?> ground))return "";
        double[][] corners={{x-hx,z-hz},{x+hx,z-hz},{x+hx,z+hz},{x-hx,z+hz}};
        for(var p:corners)if(!inside(p,ground))return "잔디·흙바닥 안으로 옮겨 주세요";
        for(int i=0;i<ground.size();i++) {
            var p=point(ground.get(i));var q=point(ground.get((i+1)%ground.size()));
            if(Math.abs(p[0]-x)<hx-1e-5&&Math.abs(p[1]-z)<hz-1e-5)return "지면 경계에 걸려요";
            for(int j=0;j<4;j++)if(crosses(p,q,corners[j],corners[(j+1)%4]))return "지면 경계에 걸려요";
        }
        for(var obstacle:(List<Map<String,Object>>)area.getOrDefault("obstacles",List.of())) {
            var shape=(List<?>)obstacle.get("polygon");String message=obstacle.get("name")+"에는 놓을 수 없어요";
            for(var p:corners)if(inside(p,shape))return message;
            for(int i=0;i<shape.size();i++) {
                var p=point(shape.get(i));var q=point(shape.get((i+1)%shape.size()));
                if(Math.abs(p[0]-x)<=hx&&Math.abs(p[1]-z)<=hz)return message;
                for(int j=0;j<4;j++)if(crosses(p,q,corners[j],corners[(j+1)%4]))return message;
            }
        }
        return "";
    }
}
