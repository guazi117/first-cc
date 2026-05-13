global A_dp;            % 进口流道截面积(流道中心处)
global A_cp;            % 出口流道截面积(流道中心处)
global A_cc;            % 并行流道截面积
global u_dp;            % 进口流道速度(流道中心处)
global u_cc;            % 并行流道速度
global u_cp;            % 出口流道速度(流道中心处)
global p_dp;            % 进口流道压力(分支处)
global p_cp;            % 出口流道压力(分支处)
global Eps_dp;          % 进口流道的局部阻力系数(分支处不转弯)
global Eps_cp;          % 出口流道的局部阻力系数(分支处不转弯) 
global Eps_dpcc;        % 进口转电池间隙的流道的局部阻力系数(分支处)
global Eps_cccp;        % 电池间隙转出口的流道的局部阻力系数(分支处)
global coef_fri_dp;     % 进口流道的沿程阻力系数 
global coef_fri_cp;     % 出口流道的沿程阻力系数 
global coef_fri_cc;     % 并行流道的沿程阻力系数
global lx_b;            % 电池宽 
global ly_b;            % 电池长
global lz_b;            % 电池长
global rho_a;           % 流体密度 
global nu_a;            % 流体的动力粘性系数
global Q0;              % 进口流量
global CoupleID;        % 选择何种迭代算法求解流阻网络模型
global CoefID;          % 控制是否考虑沿程阻力；ID<=2时计算沿程阻力系数
global num_b;           % 电池个数
global w_in;            % 进口宽度
global w_out;           % 出口宽度
global T0;              % 环境温度
global lambda_a         % 空气的热导率
global Cp_a             % 空气比热容
global rho_b            % 电池密度
global Cp_b             % 电池比热容
global Pr               % 空气普朗特数
global CC               % 放电倍率
global fFactor          % 计算沿程阻力系数的形状因子





