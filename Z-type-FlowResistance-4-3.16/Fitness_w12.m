function y = Fitness_w12(w,d1,d2,u,PlotUID)
common;
w1=w(1);w2=w(2);
lxx = lx_b*(length(d1)-1)+sum(d1);               %系统总长（除开进出口段）
theta1 = atan((w_in-w1)/(lxx));                  %进口导流板角度
theta2 =atan((w_out-w2)/(lxx));                  %出口导流板角度
Q0 = w_in*u;                                     %进口流量
%------------------计算参数-----------
calculationA_2D_impro(d1,d2,w1,w2,theta1,theta2);%计算流道截面积(流道中心处)
%--------------初始化流道速度----------------------
num = num_b+1;
u_dp = zeros(1,num);u_cc = zeros(1,num);u_cp = zeros(1,num);
u0 = Q0/A_dp(1) * ones(1,3*num);        
u_dp = u0(1:num);
u_cc = u0(num+1:2*num);
u_cp = u0(num*2+1:end);
options = []; 
while(1)
    [tempu,fval] = fsolve(@(u)fun_couple2(u,d2,CoefID),u0,options);
    maxu = max(abs(tempu-u0));                   %计算残差
    if(maxu<1e-10)
        break;
    else
        u0 = tempu;            
        u_dp = u0(1:num);      
        u_cc = u0(num+1:2*num);
        u_cp = u0(num*2+1:end);
    end
end
u_dp = tempu(1:num);u_cc = tempu(num+1:2*num);u_cp = tempu(num*2+1:end);
sum(u_cc)*0.003*0.13;
%---------%判断是否个流道速度值%---------%
if(PlotUID == 1)
    [u_dp',u_cc',u_cp']                          %分配流道、并行流道、汇合流道的速度分布
    u_cc'
end
y = var(u_cc);






