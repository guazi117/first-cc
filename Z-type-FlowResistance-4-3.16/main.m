clc;clear;
format short
common;
%------------------计算参数-----------
w_in = 0.02;                               %进口宽度,m      
w_out= 0.02;                               %出口宽度,m
w0(1)= 0.02;                               %分配流道宽度,m
w0(2)= w_out;                              %汇合流道宽度,m
CoefID = 2;                                %控制是否考虑沿程阻力；ID<=2时计算沿程阻力系数
num_b = 12;                                %电池个数
d0 = 3/1000;                               %电池间距,m

u_in =5.7692*0.02/w_in;                    %空气进口速度,m/s
T0=298.15;                                 %系统初始温度,K
fFactor =1.9;                              %计算沿程阻力系数的形状因子

rho_a = 1.165;                             %空气密度,kg/m3
Cp_a = 1005;                               %空气比热容,J/(kg*K)
lambda_a = 0.0267;                         %空气热导率,W/(m*K)
nu_a = 1.86e-5;                            %空气的动力黏性系数,kg/(m*s)
Pr=0.701;                                  %空气普朗特数

rho_b=1542.9;                              %电池密度kg/m3
Cp_b=1337;                                 %电池比热容J/(kg*K)
lx_b = 16/1000;                             
ly_b =151/1000;
lz_b = 65/1000;
CC=5;                                      %放电倍率

d = d0*ones(1,num_b+1);                    %并行流道宽度分布
deltaUcc0 = Fitness_w12(w0,d,d,u_in,1);    %计算并行流道空气速度
uu0 =[u_dp,u_cc,u_cp];
fun_couple2(uu0,d,CoefID);

T_ab = T0 * ones(1,2*num_b+1);             %微分方程组变量赋初值（25个变量，前13个为流道出口温度，后12个为电池温度）
[x,Tb]=ode15s(@calculate_battery_T,[0,3600/CC],T_ab,[],d);%计算电池温度
(real(Tb(size(Tb,1),num_b+2:2*num_b+1)))'  %电池终温

