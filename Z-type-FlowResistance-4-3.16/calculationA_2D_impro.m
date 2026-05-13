% 计算流道截面积(流道中心处)
% dl:电池间距数组； theta1，theta2：分配流道和汇合流道导流板的角度
% w1，w2：分配流道和汇合流道最小截面间距
function calculationA_2D_impro(d_1,d_2,w1,w2,theta1,theta2)
common;
num = length(d_1);                                % 支流道数目
A_dp = []; A_cc = []; A_cp = [];
A_dp = zeros(1,num); A_cp = zeros(1,num); A_cc = zeros(1,num); 
for i = 1:num
    A_cc(i) = d_2(i);                             %冷却流道的截面积（二维）
end
A_dp(1)=w_in;                                     %第1条分配流道中心处的横截面积（二维）
A_cp(1)=w2 + (d_1(1)+(lx_b/2))*tan(theta2);       %第1条汇合流道中心处的横截面积（二维）
A_cp(num)=w_out;                                  %第num条汇合流道中心处的横截面积（二维） 
A_dp(num)=w1 + (d_1(num)+(lx_b/2))*tan(theta1);   %第num条分配流道中心处的横截面积（二维）
for i = 2 : num-1
    A_cp(i) = A_cp(i-1)+(d_1(i)+lx_b)*tan(theta2);%第i条汇合流道中心处的横截面积（二维）
end
for i = num - 1:-1:2    
     A_dp(i)= A_dp(i+1)+(lx_b+d_1(i))*tan(theta1);%第i条分配流道中心处的横截面积（二维）
end
end