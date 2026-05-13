function dT = calculate_battery_T(x,T,d)
common;
num=num_b+1;
dT = zeros(2*num-1,1);
%--------------求对流换热系数---------------
Re_cc=zeros(1,num);L_cc=zeros(1,num);h_cc=zeros(1,num);Nu_cc=zeros(1,num);D_cc=zeros(1,num);Va=zeros(1,num);S=zeros(1,num);
Re_dp=zeros(1,num);h_dp=zeros(1,num);Nu_dp=zeros(1,num);D_dp=zeros(1,num);
Re_cp=zeros(1,num);h_cp=zeros(1,num);Nu_cp=zeros(1,num);D_cp=zeros(1,num);
Adp=lx_b*lz_b;Acp=lx_b*lz_b;Acc=ly_b*lz_b;       %换热面积,m2
Vb = lx_b*ly_b*lz_b;                             %单个电池体积,m3
for i = 1 : num  
    Va(i) = d(i)*ly_b*lz_b;                      %单个冷却流道体积,m3
    S(i)=d(i)*lz_b;                              %流道的截面积,m2 
end
%计算冷却流道cc的对流换热系数
for i = 1:num
    D_cc(i)=4*d(i)*lz_b/(2*(d(i)+lz_b));         %冷却流道cc的当量直径（矩形截面）
    Re_cc(i)=rho_a* D_cc(i) * u_cc(i)/nu_a;      %冷却流道cc的雷诺数
if (Re_cc(i)<=2000)
    L_cc(i)=ly_b/( D_cc(i)*Re_cc(i)*Pr);
    if (L_cc(i)<=0.001)
        Nu_cc(i)=2.236*(L_cc(i)^(-1/3));
    elseif (L_cc(i)>0.001 && L_cc(i)<=0.01)
        Nu_cc(i)=2.236*(L_cc(i)^(-1/3))+0.9;
    else
        Nu_cc(i)=8.235+0.0364*(L_cc(i)^(-1));
    end
else
    Nu_cc(i)=0.027*(Re_cc(i)^(4/5))*Pr^(1/3);
end
    h_cc(i)=lambda_a*Nu_cc(i)/ D_cc(i);          %冷却流道cc的对流换热系数    
end
%分配流道的对流换热系数
for i = 2:num
    D_dp(i)=4*A_dp(i)*lz_b/(2*(A_dp(i)+lz_b));   %分配流道dp的当量直径（矩形截面）
    Re_dp(i)=rho_a* D_dp(i) * u_dp(i)/nu_a;      %分配流道dp雷诺数
    Nu_dp(i)=0.027*(Re_dp(i)^(4/5))*Pr^(1/3);
    h_dp(i)=lambda_a*Nu_dp(i)/ D_dp(i);          %分配流道dp的对流换热系数
end
%汇合流道的对流换热系数
for i = 1:num-1
    D_cp(i)=4*A_cp(i)*lz_b/(2*(A_cp(i)+lz_b));   %汇合流道cp的当量直径（矩形截面）
    Re_cp(i)=rho_a* D_cp(i) * u_cp(i)/nu_a;      %汇合流道cp雷诺数
    Nu_cp(i)=0.027*(Re_cp(i)^(4/5))*Pr^(1/3);
    h_cp(i)=lambda_a*Nu_cp(i)/ D_cp(i);          %汇合流道cp的对流换热系数
end
%--------------求传热温差---------------
data_T_left=zeros(1,num_b);data_T_right=zeros(1,num_b);
%电池i左侧的传热温差
for i = 1 : num-1
    if T(i)==T0
        data_T_left(i)=T(num+i)-T0;
    elseif T(i)>T0
        if T(num+i)>T(i)
             data_T_left(i)=(T(i)-T0)/(log((T(num+i)-T0)/(T(num+i)-T(i))));
        elseif T(num+i)<=T(i)
             data_T_left(i)=((T(num+i)-T0)/(T(i)-T0))*(((T(num+i)-T0)^0.3275)/2)^(1/0.3275)-((T(i)-T(num+i))/(T(i)-T0))*(((T(i)-T(num+i))^0.3275)/2)^(1/0.3275);
        end
    end
%电池i右侧的传热温差        
    if T(i+1)==T0
        data_T_right(i)=T(num+i)-T0;
    elseif T(i+1)>T0
        if T(num+i)>T(i+1)
             data_T_right(i)=(T(i+1)-T0)/(log((T(num+i)-T0)/(T(num+i)-T(i+1))));
        elseif T(num+i)<=T(i+1)
             data_T_right(i)=((T(num+i)-T0)/(T(i+1)-T0))*(((T(num+i)-T0)^0.3275)/2)^(1/0.3275)-((T(i+1)-T(num+i))/(T(i+1)-T0))*(((T(i+1)-T(num+i))^0.3275)/2)^(1/0.3275);
        end
    end
end
%--------------求电池的产热量---------------
SOC=1-x/(3600/CC);
R=0.00705-0.01853*SOC+0.05894*SOC^2-0.09151*SOC^3+0.06579*SOC^4-0.01707*SOC^5;
q_gen=zeros(1,num-1);
for i = 1:num-1
    q_gen(i+num)=(((12*CC)^2)*R+0.22*(12*CC)*T(i+num)/1000);      %第i个电池的产热量,W
end

%--------------冷却流道的能量守恒方程组---------------
dT(1)=(2/(rho_a*Va(1)*Cp_a))*(h_cc(1)*Acc*data_T_left(1)-rho_a*Cp_a*S(1)*u_cc(1)*(T(1)-T0));%第1条冷却流道
for i = 2:num-1           %第2～num-1条冷却流道
    dT(i)=(2/(rho_a*Va(i)*Cp_a))*(h_cc(i)*Acc*data_T_left(i)+h_cc(i)*Acc* data_T_right(i-1)-rho_a*Cp_a*S(i)*u_cc(i)*(T(i)-T0));    
end
dT(num)=(2/(rho_a*Va(num)*Cp_a))*(h_cc(num)*Acc*data_T_right(num-1)-rho_a*Cp_a*S(num)*u_cc(num)*(T(num)-T0));%第num条冷却流道

%--------------电池的能量守恒方程组---------------
for i = 1:num-1            %第i个电池
    dT(i+num)=(1/(Vb*rho_b*Cp_b))*(q_gen(i+num)-h_cc(i)*Acc*data_T_left(i)-h_cc(i+1)*Acc*data_T_right(i)-h_dp(i+1)*Adp*(T(i+num)-T0)-h_cp(i)*Acp*(T(i+num)-T(i)));
end 
end

