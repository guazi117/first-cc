function y = fun_couple2(u,dl,ID)
common;

num = length(u)/3;
tempu = u(1:num); tempv = u(num+1:2*num); tempw = u(2*num+1:3*num);

Eps_dp = []; Eps_cp = []; Eps_dpcc = []; Eps_cccp = [];
Eps_dp = zeros(1,num); Eps_cp = zeros(1,num); 
Eps_dpcc = zeros(1,num); Eps_cccp = zeros(1,num);
q_dp = []; q_cp = []; q_dpcc = []; q_cccp = [];
q_dp = zeros(1,num); q_cp = zeros(1,num); 
q_dpcc = zeros(1,num); q_cccp = zeros(1,num);
psi_dpcc = []; psi_cccp = []; psi_cpcp=[];
psi_dpcc = zeros(1,num); psi_cccp = zeros(1,num); psi_cpcp=zeros(1,num);

for i=1:num
    % 计算分配流道dp的局部阻力系数
    if(i<num)
        q_dp(i) = tempu(i+1)*A_dp(i+1)/(tempu(i)*A_dp(i));
        Eps_dp(i) = q_dp(i)^2-1.5*q_dp(i)+0.5;
    end
    % 计算汇合流道cp的局部阻力系数
    if(i>1)
        q_cp(i) = tempw(i-1)*A_cp(i-1)/(tempw(i)*A_cp(i));
        Eps_cp(i) = 1 - q_cp(i)^2;
    end
    % 计算分配流道dp到冷却流道cc的局部阻力系数
    q_dpcc(i) = tempv(i)*A_cc(i)/(tempu(i)*A_dp(i));
    psi_dpcc(i) = A_dp(i) / A_cc(i);
    Eps_dpcc(i) = (q_dpcc(i)*psi_dpcc(i))^2-2*cos(3/8*pi)*q_dpcc(i)*psi_dpcc(i)+1;
    % 计算冷却流道cc到汇合流道cp的局部阻力系数
    q_cccp(i) = tempv(i)*A_cc(i)/(tempw(i)*A_cp(i));
    psi_cccp(i) = A_cp(i) / A_cc(i);
    Eps_cccp(i) = (q_cccp(i)*psi_cccp(i))^2+2*(2*q_cccp(i)-q_cccp(i).^2)-1; 
end

%-----------------计算流道的沿程阻力系数-----------------
coef_fri_dp = []; coef_fri_cc = []; coef_fri_cp = [];
coef_fri_dp = zeros(1,num); coef_fri_cc = zeros(1,num); coef_fri_cp = zeros(1,num); 
if(ID<=2)
    for i=1:num
        % 计算分配流道dp的沿程阻力系数
        %D_dp =2* A_dp(i);                       %分配流道的当量直径（无限大平板）
        D_dp = 4*A_dp(i)*lz_b/(2*(A_dp(i)+lz_b));%分配流道的当量直径（矩形截面）
        Re_dp = rho_a*D_dp * u_dp(i)/nu_a;       %分配流道的雷诺数
        lambda_dp = cal_lambda(Re_dp,fFactor);   %分配流道的沿程阻力系数
        l_dp = lx_b;
        coef_fri_dp(i) = lambda_dp*l_dp/D_dp;
        % 计算汇合流道cp的沿程阻力系数
        %D_cp =2* A_cp(i);                       %汇合流道的当量直径（无限大平板）
        D_cp = 4*A_cp(i)*lz_b/(2*(A_cp(i)+lz_b));%汇合流道的当量直径（矩形截面）
        Re_cp = rho_a*D_cp * u_cp(i)/nu_a;       %汇合流道的雷诺数
        lambda_cp = cal_lambda(Re_cp,fFactor);   %汇合流道的沿程阻力系数
        l_cp = lx_b;
        coef_fri_cp(i) = lambda_cp*l_cp/D_cp;
        % 计算冷却流道cc的沿程阻力系数
        %D_cc =2* dl(i);                         %冷却流道的当量直径（无限大平板）
        D_cc=4*dl(i)*lz_b/(2*(dl(i)+lz_b));      %冷却流道的当量直径（矩形截面）
        Re_cc = rho_a*D_cc * u_cc(i)/nu_a;       %冷却流道的雷诺数
        lambda_cc = cal_lambda(Re_cc,fFactor);   %并行流道的沿程阻力系数
        l_cc = ly_b;      
        coef_fri_cc(i) = lambda_cc*l_cc/D_cc;
    end
end

% H_dp=zeros(1,num);a=zeros(1,num);b=zeros(1,num);
% H_dp(1)=A_dp(1);
% for i = 2 : num
%     H_dp(i)=2*A_dp(i)-H_dp(i-1);
% end%考虑分配流道的局部阻力

y(1) = tempu(1)*A_dp(1)-Q0;
% 压力损失方程
for i = 2:num
    y(i)=coef_fri_dp(i)*(tempu(i).^2)+Eps_dp(i-1)*(tempu(i-1).^2)+coef_fri_cc(i)*(tempv(i).^2)+Eps_dpcc(i)*(tempu(i).^2)+Eps_cccp(i)*(tempw(i).^2);
    y(i)=y(i)-coef_fri_cc(i-1)*(tempv(i-1).^2)-Eps_dpcc(i-1)*(tempu(i-1).^2)-Eps_cccp(i-1)*(tempw(i-1).^2)-coef_fri_cp(i-1)*(tempw(i-1).^2)-Eps_cp(i)*(tempw(i).^2);
%     y(i)=0.25*(H_dp(i-1)^2-H_dp(i)^2)*(tempu(i)*A_dp(i)/(H_dp(i-1)*H_dp(i)))^2+coef_fri_dp(i)*(tempu(i).^2)+Eps_dp(i-1)*(tempu(i-1).^2)+coef_fri_cc(i)*(tempv(i).^2)+Eps_dpcc(i)*(tempu(i).^2)+Eps_cccp(i)*(tempw(i).^2);
%     y(i)=y(i)-coef_fri_cc(i-1)*(tempv(i-1).^2)-Eps_dpcc(i-1)*(tempu(i-1).^2)-Eps_cccp(i-1)*(tempw(i-1).^2)-coef_fri_cp(i-1)*(tempw(i-1).^2)-Eps_cp(i)*(tempw(i).^2);%考虑分配流道的局部阻力
end
% DP流量守恒方程
for i=1:num-1
    y(num+i) = tempu(i)*A_dp(i)-tempu(i+1)*A_dp(i+1)-tempv(i)*A_cc(i);
end
    y(num+num) = tempu(num)*A_dp(num)-tempv(num)*A_cc(num);
% CP流量守恒方程
for i=2:num
    y(num*2+i) = tempw(i)*A_cp(i)-tempw(i-1)*A_cp(i-1)-tempv(i)*A_cc(i);
end 
y(num*2+1) = tempw(1)*A_cp(1)-tempv(1)*A_cc(1);
end