% =========================================================================
% 双进口Z型并行微通道: 流动分布 + 双组分浓度计算
%
% == 物理模型 ==
%   下层Z型流道(水):  进口1 → 分配管dp → 通道前半段 → T型三通
%   上层Z型流道(乙醇): 进口2 → 上层集流管um → 垂直支路 → T型三通(↓垂直汇入)
%   上层流道宽度为下层的一半。汇合后经通道后半段 → 收集管cp → 出口
%
% == 摩擦模型 (参考原Z型代码 fun_couple2.m + cal_lambda.m) ==
%   达西-魏斯巴赫公式: ΔP = λ·(L/D)·0.5ρu²
%   层流(Re ≤ 3000): λ = F × 64/Re
%     F = 1.9 为矩形截面形状因子(宽高比≈1时的修正系数)
%   湍流(Re > 3000): λ = 0.3164/Re^0.25 (布拉休斯公式)
%   等效流阻: R_friction = λ·(L/D)·0.5ρ|Q|/A²  [Pa·s/m³]
%
% == 局部损失模型 (参考 fun_couple2.m 流比依赖公式) ==
%   T型分流(主路): Eps_dp   = q² - 1.5q + 0.5,  q = Q_after/Q_before
%   T型汇流(主路): Eps_cp   = 1 - q²
%   T型分流(支路): Eps_dpcc = (qψ)² - 2cos(3π/8)·qψ + 1
%   T型汇流(支路): Eps_cccp = (qψ)² + 2(2q-q²) - 1
%   等效流阻: R_local = 0.5ρ·Eps·|Q|/A²
%
% == 求解方法 ==
%   导纳矩阵节点法: 将流道网络类比为电路, 每条边的导纳 G = 1/R,
%   建立 A·P = b 线性系统后直接求解节点压力, 反算各支路流量。
%   摩擦系数和局部损失均依赖流量, 采用固定点迭代至收敛。
%
% == 节点编号 ==
%   1:num        = d[1..num]        (分配管节点)
%   num+1:2*num  = j[1..num]        (T型三通/汇合点)
%   2*num+1:3*num= c[1..num]        (收集管节点)
%   3*num+1:4*num= um[1..num]       (上层集流管节点)
%   4*num+1      = Out              (出口, 固定压力 P_out)
%
%   流量源: b(d[1]) = Q_A, b(um[1]) = Q_B
%   直接加在节点上, 无需虚拟入口节点, 避免矩阵病态。
% =========================================================================
function main()
clc; clear; close all; format short g

%% ==================== 1. 几何参数 ====================
num = 10;                  % 并行通道数量 (10条)
Lx  = 5e-4;                % 集流管单元长度(相邻通道中心距), m
Ly  = 2e-3;                % 冷却通道总长度(沿流向), m
Lz  = 1e-4;                % 展向深度(垂直纸面方向的通道尺寸), m
d   = 1e-4;                % 冷却通道高度(两个电池之间的间隙), m
w_low = 1e-4;              % 下层集流管宽度(分配管/收集管), m
w_up  = 1e-4;              % 上层集流管宽度, m (用户设定为与下层同宽)
L_vert = 2e-4;             % 垂直支路长度(上下层间距), m

%% ==================== 2. 流体物性 ====================
rho_a = 998;   mu_a = 1.0e-3;    % 流体A: 水, 密度kg/m³, 动力粘度Pa·s
rho_b = 998;   mu_b = 1.0e-3;    % 流体B: 当前设为与水同物性(示踪), 可改为乙醇等

%% ==================== 3. 边界条件 ====================
Q_A = 1e-6/60;               % 进口1流量: 1 mL/min → 1.667e-8 m³/s
Q_B = 1e-6/60;               % 进口2流量: 1 mL/min → 1.667e-8 m³/s
P_out = 0;                   % 出口表压(相对大气压), Pa
g = 9.8;                     % 重力加速度, m/s²

%% ==================== 4. 截面面积与水力直径 ====================
% 各段截面积 (矩形截面)
A_dp = w_low * Lz;            % 分配管截面积, m²
A_cp = w_low * Lz;            % 收集管截面积, m²
A_cc = d * Lz;                % 冷却通道截面积, m²
A_um = w_up * Lz;             % 上层集流管截面积, m²
A_v  = w_up * Lz;             % 垂直支路截面积(与上层集流管相同), m²

% 水力直径函数: Dh = 4A / 周长 = 4A / [2×(宽+高)]
Dh = @(A, W, Z) 4*A / (2*(W+Z));
Dh_dp = Dh(A_dp, w_low, Lz);  % 分配管水力直径, m
Dh_cp = Dh_dp;                % 收集管水力直径与分配管相同
Dh_cc = Dh(A_cc, d, Lz);      % 冷却通道水力直径, m
Dh_um = Dh(A_um, w_up, Lz);   % 上层集流管水力直径, m
Dh_v  = Dh_um;                % 垂直支路水力直径与上层相同

%% ==================== 5. 摩擦形状因子与局部损失系数 ====================
% 形状因子 F = 1.9 (矩形截面修正, 参考原Z型代码)
% 对于宽高比接近1的矩形截面, 层流摩擦因子比圆管高约90%
fFactor = 1.9;

% 出口突扩损失系数 (保留常量, 其余局部损失用流比依赖公式)
K_cp_out = 0.5;

%% ==================== 6. 节点编号方案 ====================
% 1:num        → d[1..num]        (分配管节点)
% num+1:2*num  → j[1..num]        (T型三通/汇合节点)
% 2*num+1:3*num→ c[1..num]        (收集管节点)
% 3*num+1:4*num→ um[1..num]       (上层集流管节点)
% 4*num+1      → Out              (出口节点, 固定 P_out)
nn = 4*num + 1;                 % 总节点数

%% ==================== 7. 迭代求解流网 ====================
% 初始猜测: 各通道均匀分配流量
Q1 = Q_A/num * ones(1,num);     % 各通道前半段流量(来自进口1), m³/s
Q2 = Q_B/num * ones(1,num);     % 各垂直支路流量(来自进口2), m³/s

% 集流管各段流量初值 (用于首次摩擦系数计算)
% Q1_manifold[i] = d[i]→d[i+1] 段的流量
% Q2_manifold[i] = um[i]→um[i+1] 段的流量
% Q_cp[i] = c[i]→c[i+1] 段的流量
Q1_manifold = Q1;
Q2_manifold = Q2;
Q_cp = Q1 + Q2;

% 摩擦系数计算函数: 根据雷诺数返回达西摩擦因子 λ
% lam_fcn(Re) 为向量化函数, 可同时计算多个Re值对应的λ
%   Re ≤ 3000: 层流 λ = F × 64/Re
%   Re > 3000: 湍流 λ = 0.3164/Re^0.25 (布拉休斯)
lam_fcn = @(Re) (Re<=3000).*fFactor.*64./max(Re,1e-6) + ...
                (Re>3000).*0.3164./max(Re,1e-6).^0.25;

% 达西-魏斯巴赫等效流阻计算函数
% R_fric = λ · (L/D) · 0.5ρ · |Q| / A²
% 输入: λ(摩擦系数), ρ(密度), L(长度), D(水力直径), A(截面积), Q(流量)
R_fric = @(lam, rho, L, D, A, Q) lam.*(L./D).*0.5.*rho.*abs(Q)./A.^2;

fprintf('求解流网 (Darcy-Weisbach摩擦 + 流比依赖局部损失)...\n');
for it = 1:500
    %% ---- 7a. 质量守恒: 计算各集流管段流量 ----
    % 分配管 dp: d[i]→d[i+1] 段的流量
    Q1_mf = zeros(1,num);
    Q1_mf(1) = Q_A - Q1(1);                    % d[1]→d[2]: 总流量减去第一分支
    for i = 2:num-1
        Q1_mf(i) = Q1_mf(i-1) - Q1(i);          % 沿途逐次减去各分支分流
    end
    Q1_mf(num) = Q1_mf(num-1) - Q1(num);       % 最后一段应为0 (dp末端死端)

    % 上层集流管 um: um[i]→um[i+1] 段的流量
    Q2_mf = zeros(1,num);
    Q2_mf(1) = Q_B - Q2(1);                    % um[1]→um[2]
    for i = 2:num-1
        Q2_mf(i) = Q2_mf(i-1) - Q2(i);          % 沿途逐次减去各垂直分支
    end
    Q2_mf(num) = Q2_mf(num-1) - Q2(num);       % 末端死端为0

    % 收集管 cp: c[i]→c[i+1] 段的流量 (从出口端倒推)
    Qo = Q1 + Q2;                                % 各通道汇合后总流量 (Q1+Q2)
    Qcp_mf = zeros(1,num);
    Qcp_mf(num) = Qo(num);                       % c[num]→Out: 最后一个通道的流量
    for i = num-1:-1:1
        Qcp_mf(i) = Qcp_mf(i+1) + Qo(i);         % 从出口往进口累加
    end

    % 计算混合段物性: 各通道汇合后, 水的体积分数 f1 和乙醇的体积分数 f2
    f1 = Q1 ./ max(Qo, eps);                     % 水的体积分数 (防除零)
    f2 = Q2 ./ max(Qo, eps);                     % 乙醇的体积分数
    mu_mix = f1*mu_a + f2*mu_b;                  % 混合液粘度 (流量加权平均)
    rho_mix = f1*rho_a + f2*rho_b;               % 混合液密度 (流量加权平均)

    %% ---- 7b. 摩擦流阻 (Darcy-Weisbach, 基于当前Re) ----
    % 计算各段雷诺数 Re = ρ·u·D/μ = ρ·D·|Q|/(A·μ)
    Re_dp  = rho_a*Dh_dp*abs(Q1_mf)./(A_dp*mu_a);  % 分配管各段 Re
    Re_cc1 = rho_a*Dh_cc*abs(Q1)./(A_cc*mu_a);      % 冷却通道前半段 Re
    Re_um  = rho_b*Dh_um*abs(Q2_mf)./(A_um*mu_b);   % 上层集流管各段 Re
    Re_v   = rho_b*Dh_v*abs(Q2)./(A_v*mu_b);         % 垂直支路 Re
    Re_cc2 = rho_mix.*Dh_cc.*abs(Qo)./(A_cc*mu_mix);% 冷却通道后半段 Re (混合液)
    Re_cp  = rho_mix.*Dh_cp.*abs(Qcp_mf)./(A_cp*mu_mix);% 收集管各段 Re (混合液)

    % 根据 Re 查 λ, 再算摩擦流阻
    R_dp_f  = R_fric(lam_fcn(Re_dp),  rho_a, Lx,    Dh_dp, A_dp, Q1_mf);
    R_cc1_f = R_fric(lam_fcn(Re_cc1), rho_a, Ly/2,  Dh_cc, A_cc, Q1);
    R_um_f  = R_fric(lam_fcn(Re_um),  rho_b, Lx,    Dh_um, A_um, Q2_mf);
    R_v_f   = R_fric(lam_fcn(Re_v),   rho_b, L_vert,Dh_v,  A_v,  Q2);
    R_cc2_f = R_fric(lam_fcn(Re_cc2), rho_mix, Ly/2, Dh_cc, A_cc, Qo);
    R_cp_f  = R_fric(lam_fcn(Re_cp),  rho_mix, Lx,   Dh_cp, A_cp, Qcp_mf);

    %% ---- 7c. 局部损失 (流比依赖, 参考 fun_couple2.m) ----
    % 原Z型代码中, T型三通处的局部损失系数 Eps 不是常数,
    % 而是基于流量比 q = Q_after/Q_before 和面积比 ψ 的经验公式。
    %
    % 四种情况:
    %   ① dp主路分流: Eps_dp   = q² - 1.5q + 0.5
    %   ② dp→cc支路分流: Eps_dpcc = (qψ)² - 2cos(3π/8)·qψ + 1
    %   ③ cp主路汇流: Eps_cp   = 1 - q²
    %   ④ cc→cp支路汇流: Eps_cccp = (qψ)² + 2(2q-q²) - 1
    %
    % 然后换算为等效流阻: R_local = 0.5ρ·Eps·|Q|/A²

    cos_a = cos(3*pi/8);              % ≈ 0.3827, 支路与主管夹角67.5°
    psi_dp_cc = A_dp / A_cc;          % 面积比 A_dp/A_cc (dp→cc分流)
    psi_cp_cc = A_cp / A_cc;          % 面积比 A_cp/A_cc (cc→cp汇流)
    psi_um_v  = A_um / A_v;           % 面积比 A_um/A_v (um→v分流, =1因截面相同)

    % 预分配各局部损失等效流阻数组
    Rl_dp_main = zeros(1,num);         % dp主路分流损失 (加到dp段)
    Rl_dp_br   = zeros(1,num);         % dp→cc支路分流损失 (加到cc前半段)
    Rl_cp_main = zeros(1,num);         % cp主路汇流损失 (加到cp段)
    Rl_cp_br   = zeros(1,num);         % cc→cp支路汇流损失 (加到cc后半段)
    Rl_um_main = zeros(1,num);         % um主路分流损失 (加到um段)
    Rl_um_br   = zeros(1,num);         % um→v支路分流损失 (加到垂直支路)

    for i = 1:num
        %% === dp主路: d[i-1]→d[i]→d[i+1] 的分流损失 ===
        % 到达d[i]的流量: 进口(i=1)时为Q_A, 否则为dp上游段流量+本分支流量
        if i == 1
            Q_dp_before = Q_A;
        else
            Q_dp_before = Q1_mf(i-1) + Q1(i-1);
        end
        Q_dp_after = Q1_mf(i);                    % 继续沿dp向后的流量
        q_dp = Q_dp_after / max(Q_dp_before, eps); % 流量比 (向后/到达)
        Eps_dp = q_dp^2 - 1.5*q_dp + 0.5;          % 原Z型代码公式 fun_couple2:20
        Rl_dp_main(i) = 0.5 * rho_a * Eps_dp * abs(Q_dp_after) / A_dp^2;

        %% === dp→cc支路: 从dp分流入cc前半段的损失 ===
        q_br = Q1(i) / max(Q_dp_before, eps);      % 分支流量比
        Eps_dpcc = (q_br*psi_dp_cc)^2 - 2*cos_a*(q_br*psi_dp_cc) + 1;  % fun_couple2:30
        Rl_dp_br(i) = 0.5 * rho_a * Eps_dpcc * abs(Q1(i)) / A_cc^2;

        %% === um主路: um[i-1]→um[i]→um[i+1] 的分流损失 ===
        if i == 1
            Q_um_before = Q_B;
        else
            Q_um_before = Q2_mf(i-1) + Q2(i-1);
        end
        Q_um_after = Q2_mf(i);
        q_um = Q_um_after / max(Q_um_before, eps);
        Eps_um = q_um^2 - 1.5*q_um + 0.5;           % 与dp主路同公式
        Rl_um_main(i) = 0.5 * rho_b * Eps_um * abs(Q_um_after) / A_um^2;

        %% === um→v支路: 从um分流到垂直管的损失 ===
        % 垂直管与um呈90°夹角, cos(π/2)=0, 公式简化为 (qψ)² + 1
        q_br2 = Q2(i) / max(Q_um_before, eps);
        Eps_umv = (q_br2*psi_um_v)^2 - 2*cos(pi/2)*(q_br2*psi_um_v) + 1;
        Rl_um_br(i) = 0.5 * rho_b * Eps_umv * abs(Q2(i)) / A_v^2;
    end

    for i = 1:num
        %% === cp主路: c[i-1]→c[i]→c[i+1] 的汇流损失 ===
        % c[i]下游的流量: 出口(i=num)时为总流量, 否则为cp下游段流量
        if i == num
            Q_cp_after = sum(Qo);
        else
            Q_cp_after = Qcp_mf(i+1);
        end
        Q_cp_before = Qcp_mf(i) - Qo(i);            % 到达c[i]的上游流量
        q_cp = Q_cp_before / max(Q_cp_after, eps);   % 流量比 (上游/下游)
        Eps_cp = 1 - q_cp^2;                          % 原Z型代码公式 fun_couple2:25
        Rl_cp_main(i) = 0.5 * rho_mix(i) * Eps_cp * abs(Q_cp_after) / A_cp^2;

        %% === cc→cp支路: 从cc后半段汇流入cp的损失 ===
        q_br3 = Qo(i) / max(Q_cp_after, eps);        % 分支流量比
        Eps_cccp = (q_br3*psi_cp_cc)^2 + 2*(2*q_br3 - q_br3.^2) - 1;  % fun_couple2:34
        Rl_cp_br(i) = 0.5 * rho_mix(i) * Eps_cccp * abs(Qo(i)) / A_cc^2;
    end

    % 出口突扩损失 (c[num]→Out, 截面突然扩大到大气)
    Rl_cp_out = 0.5 * rho_mix(end) * K_cp_out * abs(sum(Qo)) / A_cp^2;

    %% ---- 7d. 总流阻与导纳 ----
    % 每条边的总流阻 = 摩擦流阻 + 局部损失流阻
    R_dp_cc1 = R_cc1_f + Rl_dp_br;            % d→j边: 通道前半段摩擦 + dp→cc分流损失
    R_cc2_cp = R_cc2_f + Rl_cp_br;            % j→c边: 通道后半段摩擦 + cc→cp汇流损失
    R_um_v   = R_v_f   + Rl_um_br;            % um→j边: 垂直管摩擦 + um→v分流损失
    R_cp_last= R_cp_f(end) + Rl_cp_out;       % c[num]→Out: 末段摩擦 + 出口损失

    % 导纳 G = 1/R (相当于电导, 单位 m³/(Pa·s))
    G_cc1 = 1./R_dp_cc1;                      % d→j边导纳
    G_cc2 = 1./R_cc2_cp;                      % j→c边导纳
    G_dp  = 1./(R_dp_f + Rl_dp_main);         % d[i]↔d[i+1]边导纳 (含主路分流损失)
    G_cp  = 1./(R_cp_f + Rl_cp_main);         % c[i]↔c[i+1]边导纳 (含主路汇流损失)
    G_um  = 1./(R_um_f + Rl_um_main);         % um[i]↔um[i+1]边导纳 (含主路分流损失)
    G_v   = 1./R_um_v;                        % um→j边导纳
    G_cp_last = 1/R_cp_last;                  % c[num]→Out 边导纳

    %% ---- 7e. 组装线性系统 A·P = b ----
    % 导纳矩阵法:
    %   对于节点m, 与节点n之间有导纳G的边:
    %     A(m,m) += G, A(m,n) -= G  (流出)
    %     A(n,n) += G, A(n,m) -= G  (流入)
    %   流量源 b(m): 正值为注入节点的流量
    A = sparse(nn, nn);
    b = zeros(nn, 1);
    b(1) = Q_A;                                % d[1] ← 进口1流量注入
    b(3*num+1) = Q_B;                          % um[1] ← 进口2流量注入

    % 重力修正: 垂直支路中的流体柱产生 ρgh 压差
    % 等效为流量源: j[i] 获得 G_v·ρgh 的额外流入
    %            um[i] 有 G_v·ρgh 的额外流出
    for i = 1:num
        b(num+i)   = b(num+i)   + G_v(i)*rho_b*g*L_vert;
        b(3*num+i) = b(3*num+i) - G_v(i)*rho_b*g*L_vert;
    end

    % 添加各条边到导纳矩阵:
    % d[i] ↔ d[i+1] (分配管各段)
    for i = 1:num-1
        A(i,i)=A(i,i)+G_dp(i); A(i,i+1)=A(i,i+1)-G_dp(i);
        A(i+1,i+1)=A(i+1,i+1)+G_dp(i); A(i+1,i)=A(i+1,i)-G_dp(i);
    end
    % d[i] ↔ j[i] (冷却通道前半段)
    for i = 1:num
        r=i; c=num+i; g=G_cc1(i);
        A(r,r)=A(r,r)+g; A(r,c)=A(r,c)-g;
        A(c,c)=A(c,c)+g; A(c,r)=A(c,r)-g;
    end
    % j[i] ↔ c[i] (冷却通道后半段)
    for i = 1:num
        r=num+i; c=2*num+i; g=G_cc2(i);
        A(r,r)=A(r,r)+g; A(r,c)=A(r,c)-g;
        A(c,c)=A(c,c)+g; A(c,r)=A(c,r)-g;
    end
    % c[i] ↔ c[i+1] (收集管各段)
    for i = 2*num+1 : 3*num-1
        j = i - 2*num; g = G_cp(j);
        A(i,i)=A(i,i)+g; A(i,i+1)=A(i,i+1)-g;
        A(i+1,i+1)=A(i+1,i+1)+g; A(i+1,i)=A(i+1,i)-g;
    end
    % c[num] → Out (收集管到出口, 含出口损失)
    A(3*num,3*num)=A(3*num,3*num)+G_cp_last;
    A(3*num,nn)=A(3*num,nn)-G_cp_last;
    A(nn,nn)=A(nn,nn)+G_cp_last;
    A(nn,3*num)=A(nn,3*num)-G_cp_last;
    % um[i] ↔ um[i+1] (上层集流管各段)
    for i = 3*num+1 : 4*num-1
        A(i,i)=A(i,i)+G_um(i-3*num);
        A(i,i+1)=A(i,i+1)-G_um(i-3*num);
        A(i+1,i+1)=A(i+1,i+1)+G_um(i-3*num);
        A(i+1,i)=A(i+1,i)-G_um(i-3*num);
    end
    % um[i] ↔ j[i] (垂直支路)
    for i = 1:num
        r=3*num+i; c=num+i; g=G_v(i);
        A(r,r)=A(r,r)+g; A(r,c)=A(r,c)-g;
        A(c,c)=A(c,c)+g; A(c,r)=A(c,r)-g;
    end
    % 出口边界条件: 固定压力 P_out
    A(nn,:) = 0; A(nn,nn) = 1; b(nn) = P_out;

    %% ---- 7f. 求解线性系统 A·P = b ----
    % MATLAB 反斜杠: 对稀疏矩阵自动选择直接法求解
    P = A \ b;                               % 节点压力向量, Pa

    %% ---- 7g. 从节点压力反算各支路流量 ----
    Q1n = zeros(1,num);
    Q2n = zeros(1,num);
    for i = 1:num
        % d[i]→j[i] 流量: Q = G·ΔP = G_cc1(i) × (P_d[i] - P_j[i])
        Q1n(i) = max(G_cc1(i) * (P(i) - P(num+i)), 0);
        % um[i]→j[i] 流量: 包含压力差驱动 + 重力ρgh驱动
        Q2n(i) = max(G_v(i)*(P(3*num+i)-P(num+i)) + G_v(i)*rho_b*g*L_vert, 0);
    end
    % 流量守恒归一化: 确保总流量精确等于边界条件 (消除数值误差累积)
    if sum(Q1n) > 0; Q1n = Q1n / sum(Q1n) * Q_A; end
    if sum(Q2n) > 0; Q2n = Q2n / sum(Q2n) * Q_B; end

    %% ---- 7h. 收敛判定 ----
    % 计算两次迭代间流量的相对变化量
    err = max(abs([Q1n-Q1, Q2n-Q2]) ./ max([abs(Q1), abs(Q2), eps]));
    Q1 = Q1n; Q2 = Q2n;
    if mod(it,50)==1
        fprintf('  it%3d  err=%.2e  Q1[1]=%.4f  Q1[%d]=%.4f\n',...
            it, err, Q1(1)*60*1e6, num, Q1(end)*60*1e6);
    end
    if err < 5e-10
        fprintf('  收敛于第%d步\n', it);
        break;
    end
end
Qo = Q1 + Q2;     % 汇合后各通道总流量, m³/s

%% ==================== 8. 结果输出 ====================
% 提取各节点组压力
P_d  = P(1:num);                               % 分配管节点压力 d[1..num]
P_j  = P(num+1 : 2*num);                       % T型三通节点压力 j[1..num]
P_c  = P(2*num+1 : 3*num);                     % 收集管节点压力 c[1..num]
P_um = P(3*num+1 : 4*num);                     % 上层集流管节点压力 um[1..num]

fprintf('\n====== 双进口Z型混合流道 ======\n');
fprintf('Q_A=%.4f mL/min (进口1)  Q_B=%.4f mL/min (进口2)\n', Q_A*60*1e6, Q_B*60*1e6);
fprintf('Pin1=%.2f Pa  Pin2=%.2f Pa\n', P_d(1), P_um(1));
fprintf('%-5s %-10s %-10s %-10s %-8s %-8s\n', ...
    '通道', 'Q1(mL/min)', 'Q2(mL/min)', 'Qout(mL/min)', 'u(mm/s)', 'C_B(%)');
for i = 1:num
    Cb = Q2(i) / max(Qo(i), eps) * 100;         % 流体B的质量分数, %
    fprintf('%-5d %-10.4f %-10.4f %-10.4f %-8.2f %-8.1f\n',...
        i, Q1(i)*60*1e6, Q2(i)*60*1e6, Qo(i)*60*1e6, ...
        Qo(i)/A_cc*1e3, Cb);
end
% 流速不均匀系数: 变异系数 CV = 标准差/均值, 越小越均匀
fprintf('CV(流速)=%.4f\n', std(Qo/A_cc) / mean(Qo/A_cc));

%% ==================== 9. 绘图 ====================
figure(1); set(gcf,'Position',[100,100,1000,420]);
subplot(1,3,1);
bar([Q1; Q2; Qo]' * 60*1e6);
xlabel('通道编号'); ylabel('流量 (mL/min)');
legend({'Q1(进口1)', 'Q2(进口2)', '混合后'}, 'Location', 'northwest');
title('各通道流量分配'); grid on;

subplot(1,3,2);
C_B = Q2 ./ max(Qo, eps) * 100;
bar(C_B); xlabel('通道编号'); ylabel('C_B (wt%)');
title('混合后 B 组分浓度'); grid on; ylim([0 100]);

subplot(1,3,3);
bar(Qo/A_cc * 1e3); xlabel('通道编号'); ylabel('流速 (mm/s)');
title('汇合后各通道流速'); grid on;
sgtitle('双进口Z型并行微通道 — 流动与混合');

figure(2); set(gcf,'Position',[150,150,850,300]);
subplot(1,2,1);
plot(1:num, Q1/A_cc*1e3, 'o-', ...
     1:num, Q2/A_v*1e3,  's-', ...
     1:num, Qo/A_cc*1e3, '^-');
xlabel('通道编号'); ylabel('流速 (mm/s)');
legend('u_A (前半段)', 'u_B (垂直管)', 'u_out (汇合后)', 'Location', 'best');
title('各段流速分布'); grid on;

subplot(1,2,2);
plot(1:num, P_d, 'o-', 1:num, P_j, 's-', ...
     1:num, P_c, 'd-', 1:num, P_um, '^-');
xlabel('通道编号'); ylabel('压力 (Pa)');
legend('P_d (分配管)', 'P_j (T型节点)', 'P_c (收集管)', 'P_{um} (上层管)', ...
       'Location', 'best');
title('节点压力分布'); grid on;

end
