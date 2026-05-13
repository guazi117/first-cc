clc; clear;

%% 1. 读取图像序列
% --------------------------------------
% 方式一 : 按文件编号顺序读取图片（已注释）
% files = cell(20, 1);
% for i = 1:10
%     files{i} = fullfile([num2str(i), '.jpg']);
% end
% --------------------------------------
% 方式二 : 手动输入（用于测试，已注释）
% files = {'1.jpg', '2.jpg'};
% --------------------------------------
% 实际使用：从指定文件夹读取所有 .jpg 图像文件
files = dir(fullfile('E:\acoustic heat transfer\nanofluid 30_40PZT flow boiling\成核位点气泡追踪视频\basic fluid\0.1m_s_20w_cm2_乙醇\cropped_images\','*.jpg'));
% --------------------------------------
lengthFiles = length(files);        % 图像总帧数
A = cell(lengthFiles, 1);           % 用 cell 数组存储每帧图像的矩阵数据

% 循环读取每一帧图像
for i = 1:lengthFiles
    % 拼接完整路径并读取图像
    Img = imread(strcat('E:\acoustic heat transfer\nanofluid 30_40PZT flow boiling\成核位点气泡追踪视频\basic fluid\0.1m_s_20w_cm2_乙醇\cropped_images\', files(i).name));
    A{i, 1} = Img;                  % 存储原始图像（彩色 RGB，如需灰度可用 rgb2gray）
    disp(strcat('E:\acoustic heat transfer\nanofluid 30_40PZT flow boiling\成核位点气泡追踪视频\basic fluid\0.1m_s_20w_cm2_乙醇\cropped_images\', files(i).name))  % 打印当前读取的文件路径
    % imshow(Img)
end

%% 2. 图像预处理：增强对比度、二值化、填充空洞、去噪
for uu = 1:lengthFiles
    % 将图像归一化到 [0,1] 再转回 uint8 —— 目的是统一图像的数值范围
    A{uu,1} = im2double(A{uu,1});
    A{uu,1} = im2uint8(A{uu,1});

    % 对比度调整：将 [0, 0.8] 范围的像素拉伸到 [0, 1]，增强亮区域对比度
    A{uu,1} = imadjust(A{uu,1},[0 0.8],[]);
    % 二值化：像素值 > 50 设为 1（白色，代表气泡区域），其余为 0
    A{uu,1} = A{uu,1} > 50;
    % 填充二值图像中的空洞（气泡内部可能因反光形成的黑色区域）
    A{uu,1} = imfill(A{uu,1}, 'holes');

    % 高斯滤波平滑：去除噪声点，同时保留气泡边缘
    sigma = 2;                                              % 高斯核标准差
    H = fspecial('gaussian', [3*sigma*2+1, 3*sigma*2+1], sigma); % 创建高斯滤波器（尺寸约为 6*sigma+1）
    A{uu,1} = imfilter(A{uu,1}, H, 'replicate');           % 用高斯核滤波，边界用复制方式填充
end

% figure(1)
% imshow(A{1,1});

%% 3. 气泡追踪：识别相邻帧之间的气泡匹配关系，绘制运动轨迹
frame_interval = 200;       % 每次处理的帧窗口大小（每 200 帧重新初始化一次追踪）
frame_add = frame_interval - 2;  % 每个窗口内连续追踪的帧对数 = 198 对
colorMap = jet(64);         % 颜色映射表（64 种颜色，用于区分不同窗口的轨迹）
centroids_all = [];         % 存储所有帧的质心坐标（当前未使用）
centroids_points = [];      % 存储最终的成核位点坐标（新气泡首次出现的位置）
centroidsvv = [];           % 临时变量（当前未使用）
centroids4 = [];            % 上一窗口最后一帧的预测质心，用于去重

% 外层循环：滑动窗口处理，每次跨越 frame_interval 帧
for vv = 1:frame_interval:lengthFiles
    % 根据当前窗口在总序列中的位置，从颜色映射表中选取颜色
    colorIndex = ceil(64*vv / lengthFiles);
    lineColor = colorMap(colorIndex, :);
    % 以下两行用于一次性获取当前帧的所有质心（已注释，改用逐对追踪）
    % svv = regionprops(A{vv, 1}, 'centroid');
    % centroidsvv = cat(1, svv.Centroid);
    % centroids_all = [centroids_all; centroidsvv];

    % 内层循环：在当前窗口内逐对处理相邻帧（ww 与 ww+1）
    for ww = vv:1:vv+frame_add
        % 检测第 ww 帧和 ww+1 帧中的连通区域（气泡），获取质心坐标
        s1 = regionprops(A{ww, 1}, 'centroid');
        s2 = regionprops(A{ww + 1, 1}, 'centroid');
        centroids1 = cat(1, s1.Centroid);   % 当前帧的气泡质心坐标，尺寸 [x1, 2]
        centroids2 = cat(1, s2.Centroid);   % 下一帧的气泡质心坐标，尺寸 [x2, 2]
        % figure(3)
        % plot(centroids(:,1),centroids(:,2),'*')

        [x1, ~] = size(centroids1);         % 当前帧的气泡数量
        [x2, ~] = size(centroids2);         % 下一帧的气泡数量

        %% ----------------------------------------------------------------
        % 3.1 气泡追踪算法（基于概率模型的迭代匹配）
        % ----------------------------------------------------------------
        Tm = 5;                     % 最大匹配距离阈值（像素）：超过此距离认为不可能是同一个气泡

        % 计算位移矩阵 Dij：Dij{i,j} = 从气泡 i（当前帧）到气泡 j（下一帧）的位移向量
        Dij = cell(x1, x2);
        Dij_len = zeros(x1, x2);    % 位移向量的长度（欧氏距离）
        for i = 1:x1
            for j = 1:x2
                Dij{i, j} = centroids2(j, :) - centroids1(i, :);  % 位移向量
                Dij_len(i, j) = norm(Dij{i, j});                  % 位移距离
            end
        end

        % 计算每个气泡 i 在位移阈值 Tm 内的候选匹配数量
        N = sum(Dij_len < Tm, 2);   % N(i) = 第 i 个气泡在下一帧中的候选匹配数
        iter_max = 20;              % 迭代优化的最大次数

        %% 初始化概率矩阵 Pij 和 Pi
        % Pij(i,j) = 气泡 i（当前帧）匹配气泡 j（下一帧）的概率
        % Pi(i)    = 气泡 i 消失（不匹配任何下一帧气泡）的概率
        Pij = zeros(x1, x2);        % 匹配概率矩阵
        Pi = zeros(x1, 1);          % 消失概率向量
        Pij_mao = zeros(x1, x2);    % 更新过程中的临时概率矩阵

        for i = 1:x1
            % 初始概率分配：在阈值内的每个候选匹配均匀分配，同时保留消失概率
            Pij(i, Dij_len(i, :) < Tm) = 1 / (N(i) + 1);
            Pi(i, 1) = 1 / (N(i) + 1);  % 消失概率与其他候选匹配概率相同
        end

        %% 计算当前帧内气泡之间的距离矩阵 Dik（用于空间一致性约束）
        % Dik(i,k) = 当前帧中气泡 k 相对于气泡 i 的位置
        Dik = cell(x1, x1);
        Dik_len = zeros(x1, x1);
        for i = 1:x1
            for k = 1:x1
                Dik{i, k} = centroids1(k, :) - centroids1(i, :);  % 帧内相对位置
                Dik_len(i, k) = norm(Dik{i, k});                   % 帧内距离
            end
        end

        %% 计算自适应空间邻域阈值 Tn
        % Tn(i) = 第 i 行位移距离的第 5 百分位数
        % 用于判断哪些气泡是气泡 i 的"邻居"（比固定阈值更鲁棒）
        Tn = zeros(size(Dij_len, 1), 1);
        for i = 1:size(Tn, 1)
            Tn(i) = prctile(Dij_len(i,:), 5);
        end

        %% 迭代优化概率矩阵 Pij（核心算法）
        H = 0.3;                    % 自一致性权重：保留自身原有概率的比例
        L = 3.0;                    % 邻域一致性权重：邻居气泡匹配结果的影响
        Tq = Tm * sin(deg2rad(8));  % 位移相似性阈值：允许的位移方向偏差 ~8 度对应的距离

        for iter = 1:iter_max
            for i = 1:x1
                for j = 1:x2
                    % 计算邻域一致性支持项 Pklsum
                    % 原理：如果气泡 i 的邻居 k 也匹配了某个气泡 l，
                    % 且 k→l 的位移与 i→j 的位移相近，则增加 i→j 的置信度
                    Pklsum = 0;
                    for k = 1:x1
                        if i~=k && Dik_len(i, k) < Tn(i)    % 只考虑 i 的邻域内的气泡
                            for l = 1:x2
                                % 检查 k→l 是否是有效匹配，且位移与 i→j 相似
                                if Dij_len(k, l) < Tm && norm(Dij{k, l} - Dij{i, j}) < Tq
                                    Pklsum = Pklsum + Pij(k, l);
                                end
                            end
                        end
                    end
                    % 更新临时概率：自一致性部分 + 邻域一致性部分
                    Pij_mao(i, j) = H * Pij(i, j) + L * Pklsum;
                end

                % 归一化：确保概率之和为 1（所有匹配概率 + 消失概率 = 1）
                all_probability = sum(Pij_mao(i, :)) + Pi(i, 1);
                Pi(i, 1) = Pi(i, 1) / all_probability;     % 更新消失概率
                for j = 1:x2
                    Pij(i, j) = Pij_mao(i, j) / all_probability;  % 更新匹配概率
                end
            end
        end

        %% 提取高置信度的匹配轨迹
        % 只保留匹配概率 > 0.9 的气泡匹配，其余的认为气泡已消失
        Di_traj = zeros(x1, 2);     % 高置信度匹配的位移向量
        for i = 1:x1
            Pi_traj = Pij(i, :) > 0.9;  % 找到概率大于 0.9 的匹配
            if sum(Pi_traj) > 0
                Di_traj(i, :) = Dij{i, Pi_traj};  % 保留该匹配的位移
            else
                centroids1(i,:) = NaN;  % 无高置信度匹配 → 标记该气泡已消失
            end
        end
        centroids3 = centroids1 + Di_traj;  % 预测当前帧气泡在下一帧中的位置

        %% 绘制轨迹图（已注释，可取消注释查看每个窗口的轨迹）
        % figure(3);
        % set(gca,'YDir','reverse');
        % hold on
        % for i = 1:1:x1
        %     line([centroids1(i,1), centroids3(i,1)], [centroids1(i,2), centroids3(i,2)], ...
        %          'Color',lineColor, 'LineWidth',1);
        %     hold on
        % end
        % hold off;
        % axis equal;
        % xlim([0 size(A{uu,1},1)]);
        % ylim([0 size(A{uu,1},1)]);

        %% 记录成核位点（新气泡首次出现的位置）
        % 核心逻辑：如果当前帧的气泡质心未出现在上一帧的预测结果中，
        % 则认为它是一个新产生的气泡（成核位点）
        if ww ~= 1
            % 找出在当前帧中出现、且上一帧已存在的气泡（已被追踪到的）
            indices = ismember(centroids4, centroids1, 'rows');
            centroids1(indices) = NaN;       % 将已追踪到的气泡标记为 NaN

            % 提取未被追踪到的气泡（即新出现的气泡）的质心
            nonNaNRows = ~any(isnan(centroids1), 2);
            centroids1 = centroids1(nonNaNRows, :);

            % 将新气泡的质心坐标记录到成核位点集合中
            centroids_points = [centroids_points; centroids1];
        end
        % 更新：将当前帧的预测质心保存，供下一帧去重使用
        centroids4 = centroids3;
    end
end

% figure(2)
% plot(centroids_points(:, 1), centroids_points(:, 2), '*');

%% 4. 对成核位点进行 DBSCAN 密度聚类
epsilon = 2;        % 邻域半径：两个点之间的最大距离，小于此值视为"邻接"
MinPts = 6;         % 最小邻接点数：一个点周围需要至少 MinPts 个点才能成为核心点
IDX = DBSCAN(centroids_points, epsilon, MinPts);  % 执行 DBSCAN 聚类

% 绘制聚类结果：不同类别用不同颜色显示
figure(4)
PlotClusterinResult(centroids_points, IDX);
set(gca, 'YDir', 'reverse');  % 反转 Y 轴（图像坐标系 Y 轴向下）
title(['DBSCAN Clustering (\epsilon = ' num2str(epsilon) ', MinPts = ' num2str(MinPts) ')']);

% centroids_all = xlsread('E:\Al2O3 nanofluid flow boiling\Amorphous alumina\regonize\watershed\data.xlsx');

% 绘制每个聚类的平均坐标（即每个成核位点的中心位置）
figure(5)
PlotClusterAverageResult(centroids_points, IDX);
set(gca, 'YDir', 'reverse');
