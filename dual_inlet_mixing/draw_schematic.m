% =========================================================================
% 绘制双进口Z型并行微通道几何示意图
% 上层流道宽度为下层的一半, 垂直支路为矩形截面
% =========================================================================
function draw_schematic()
clc; clear; close all;

%% ===== 几何参数 (与main.m一致) =====
num = 10;                 % 通道数
Lx  = 0.5e-3;             % 集流管单元长度 m
Ly  = 2.0e-3;             % 冷却通道总长 m
Lz  = 0.1e-3;             % 展向宽度(垂直纸面) m
d   = 0.1e-3;             % 冷却通道高度(间隙) m
w_low = 0.1e-3;           % 下层集流管宽度 m
w_up  = w_low/2;          % 上层集流管宽度 (减半) m
L_vert = 0.2e-3;          % 垂直支路长度(上下层间距) m

% 转mm
Lx_mm=Lx*1e3; Ly_mm=Ly*1e3; d_mm=d*1e3; wl_mm=w_low*1e3; wu_mm=w_up*1e3; Lv_mm=L_vert*1e3;

%% ===== 绘图设置 =====
figure('Position',[100,100,1100,620],'Color','w'); hold on; axis off; axis equal;

% 颜色
cdp=[0.2 0.5 0.8]; cc1=[0.3 0.7 0.3]; cc2=[0.15 0.5 0.15];
ccp=[0.9 0.5 0.15]; cum=[0.7 0.2 0.5]; cv=[0.85 0.65 0.2]; cj=[1 0 0];

% 布局参数: sc缩放因子, 使微米级通道在图上可见
sc = 40;                % 1mm = 40px 缩放
xl = Lx_mm * sc;        % 通道单元长度 px
yl = Ly_mm * sc;        % 通道总长 px
gap = d_mm * sc;        % 通道间距 px
wlm = max(wl_mm*sc, 5); % 下层集流管宽, 最小5px
wum = max(wu_mm*sc, 3); % 上层集流管宽 (减半)

x0 = 50; y0 = 60;       % 绘图起点

%% ===== 1. 分配管 dp (下层底部) =====
y_dp  = y0 - wlm - 10;
x_dp  = x0 - xl/2;
w_dp  = num*(xl+gap) - gap + xl;  % 总宽度
fill([x_dp x_dp+w_dp x_dp+w_dp x_dp],[y_dp y_dp y_dp+wlm y_dp+wlm],...
    cdp,'EdgeColor','k','LineWidth',1.5);
text(x0+num*(xl+gap)/2-xl, y_dp-5, ...
    '分配管 dp (w=0.1mm)', 'Horizontal','center','FontSize',10,'FontWeight','bold','Color',cdp);

%% ===== 2. 冷却通道 × 10条 =====
for i = 1:num
    xc = x0 + (i-1)*(xl+gap);
    % 前半段 (水)
    fill([xc xc+xl xc+xl xc],[y0 y0 y0+yl/2 y0+yl/2],cc1,'EdgeColor','k','LineWidth',1.5);
    % 后半段 (混合)
    fill([xc xc+xl xc+xl xc],[y0+yl/2 y0+yl/2 y0+yl y0+yl],cc2,'EdgeColor','k','LineWidth',1.5);
    % T型节点 (红点)
    plot(xc+xl/2, y0+yl/2, 'o','MarkerSize',8,'MarkerFaceColor',cj,'Color','k','LineWidth',1.5);
end

%% ===== 3. 收集管 cp (下层顶部) =====
y_cp = y0 + yl + 10;
fill([x_dp x_dp+w_dp x_dp+w_dp x_dp],[y_cp y_cp y_cp+wlm y_cp+wlm],...
    ccp,'EdgeColor','k','LineWidth',1.5);
text(x0+num*(xl+gap)/2-xl, y_cp+wlm+5, ...
    '收集管 cp (w=0.1mm)', 'Horizontal','center','FontSize',10,'FontWeight','bold','Color',ccp);

%% ===== 4. 上层集流管 um (宽度减半) =====
% 上层集流管比下层窄 (w_up = w_low/2)
y_um = y_cp + wlm + 35;
% 上层集流管居中对齐
x_um_center = x0 + num*(xl+gap)/2 - xl/2;
% 但为显示清晰, 保持与下层同一起点并居中
x_um_start = x0 + (w_dp - w_dp)/2;  % 与下层同宽起点

% 实际宽度只有w_dp的一半? 不对, 集流管宽度是w_up, 不是总宽度减半
% w_up是集流管本身的宽度(垂直纸面方向), 不是水平方向的宽度
% 水平方向的上层集流管总长与下层相同 (num个通道)
% 但管道的"宽度"方向尺寸(截面的一个边长)减半

% 上层集流管的水平布局与下层相同 (同样覆盖所有通道)
% 但截面的宽度方向(w_up)只有下层的一半
% 在示意图上, 修改注释即可, 图形无法体现截面尺寸

fill([x_dp x_dp+w_dp x_dp+w_dp x_dp],[y_um y_um y_um+wlm y_um+wlm],...
    cum,'EdgeColor','k','LineWidth',1.5);
text(x0+num*(xl+gap)/2-xl, y_um+wlm+5, ...
    '上层集流管 um (w=0.05mm=下层一半)', ...
    'Horizontal','center','FontSize',10,'FontWeight','bold','Color',cum);

%% ===== 5. 垂直支路 (um → T节点, 矩形截面) =====
for i = 1:num
    xc = x0 + (i-1)*(xl+gap) + xl/2;
    % 用细矩形表示垂直支路 (宽度与通道同比例)
    vw = max(wum, 2);  % 垂直支路宽度
    fill([xc-vw/2 xc+vw/2 xc+vw/2 xc-vw/2],...
         [y_um+wlm y_um+wlm y_cp y_cp],...
         cv,'EdgeColor','k','LineWidth',1);
end

%% ===== 6. 流向标注 =====
text(8, y0+yl/2, '▶','FontSize',14,'Color',cdp);
text(5, y0+yl/2-18, '进口1(水)','FontSize',10,'FontWeight','bold','Color',cdp);

text(x0+num*(xl+gap)+10, y_cp+wlm/2, '▶','FontSize',14,'Color',ccp);
text(x0+num*(xl+gap)+15, y_cp+wlm/2-10, '出口','FontSize',10,'FontWeight','bold','Color',ccp);

text(x0+num*(xl+gap)/2-xl, y_um+wlm/2, '▼','FontSize',14,'Color',cum);
text(x0+num*(xl+gap)/2-xl, y_um+wlm/2-20, '进口2(乙醇)','FontSize',10,'FontWeight','bold','Color',cum,'Horizontal','center');

%% ===== 7. 通道编号 =====
for i = 1:min(4,num)
    text(x0+(i-1)*(xl+gap)+xl/2, y_cp+wlm+12, sprintf('#%d',i),...
        'FontSize',8,'Horizontal','center');
end
text(x0+4.5*(xl+gap), y_cp+wlm+12, '...','FontSize',12,'Horizontal','center');
for i = num-2:num
    text(x0+(i-1)*(xl+gap)+xl/2, y_cp+wlm+12, sprintf('#%d',i),...
        'FontSize',8,'Horizontal','center');
end

%% ===== 8. 尺寸标注 =====

% Ly (冷却通道长度)
x_dim = x0+num*(xl+gap)+15;
plot([x_dim x_dim],[y0 y0+yl],'k-','LineWidth',1);
plot([x_dim-4 x_dim],[y0 y0],'k-','LineWidth',1);
plot([x_dim-4 x_dim],[y0+yl y0+yl],'k-','LineWidth',1);
text(x_dim+6, y0+yl/2, 'L_y=2mm','FontSize',11,'FontWeight','bold');

% Lx + d (通道间距)
y_dim2 = y0 - wlm - 25;
x1 = x0+xl/2; x2 = x0+xl/2+xl+gap;
plot([x1 x2],[y_dim2 y_dim2],'Color','k','LineWidth',1);
plot([x1 x1],[y_dim2-3 y_dim2+3],'Color','k','LineWidth',1);
plot([x2 x2],[y_dim2-3 y_dim2+3],'Color','k','LineWidth',1);
text((x1+x2)/2, y_dim2-5, 'L_x+d=0.6mm','FontSize',10,'FontWeight','bold','Horizontal','center');

% d (通道高度)
x_dim3 = x0+num*(xl+gap)+25;
text(x_dim3+3, y0+yl/2, '[ d=0.1mm ]','FontSize',10,'FontWeight','bold','Rotation',90);

% w_low (下层集流管宽)
x_dim4 = x_dp-18;
plot([x_dim4 x_dim4],[y_dp y_dp+wlm],'Color','k','LineWidth',1);
plot([x_dim4-3 x_dim4+3],[y_dp y_dp],'Color','k','LineWidth',1);
plot([x_dim4-3 x_dim4+3],[y_dp+wlm y_dp+wlm],'Color','k','LineWidth',1);
text(x_dim4-12, y_dp+wlm/2, 'w_{low}','FontSize',11,'FontWeight','bold','Horizontal','center');

% w_up (上层集流管宽) - 标在um上
x_dim5 = x_dp-18;
y_um_mid = y_um + wlm/2;
plot([x_dim5 x_dim5],[y_um y_um+wlm],'Color','k','LineWidth',1);
plot([x_dim5-3 x_dim5+3],[y_um y_um],'Color','k','LineWidth',1);
plot([x_dim5-3 x_dim5+3],[y_um+wlm y_um+wlm],'Color','k','LineWidth',1);
text(x_dim5-12, y_um_mid, 'w_{up}=w_{low}/2','FontSize',10,'FontWeight','bold','Horizontal','center','Color',cum);

% L_vert (垂直支路长度)
x_dim6 = x0+num*(xl+gap)+30;
plot([x_dim6 x_dim6],[y_um+wlm y_cp],'b--','LineWidth',1);
plot([x_dim6-3 x_dim6+3],[y_um+wlm y_um+wlm],'b-','LineWidth',1);
plot([x_dim6-3 x_dim6+3],[y_cp y_cp],'b-','LineWidth',1);
text(x_dim6+5, (y_um+wlm+y_cp)/2, 'L_{vert}=0.2mm','FontSize',11,'FontWeight','bold','Color','b');

% Lz (展向深度, 纸面垂直方向)
text(x0+num*(xl+gap)+38, y0+yl*0.7, 'L_z=0.1mm (垂直纸面)',...
    'FontSize',10,'FontWeight','bold','Color',[0.4 0.4 0.4]);

%% ===== 9. 流速标注 =====
text(x0+xl/2, y0+yl/4, 'Q_1 (水)','FontSize',9,'Horizontal','center','Color',[0 0.5 0],'FontWeight','bold');
text(x0+xl/2, y0+3*yl/4, 'Q_1+Q_2 (混合)','FontSize',9,'Horizontal','center','Color',[0 0.5 0],'FontWeight','bold');
text(x0+xl/2, (y_um+wlm+y_cp)/2, 'Q_2 (乙醇)','FontSize',9,'Horizontal','center','Color',cv,'FontWeight','bold');

%% ===== 10. T型节点标注 =====
text(x0+xl/2, y0+yl/2-10, 'T型三通(汇合)','FontSize',9,'Color',cj,'Horizontal','center','FontWeight','bold');

%% ===== 11. 图例 =====
lx = x0+num*(xl+gap)+45; ly0 = y0+5;
leg = {cdp,'分配管 dp (下层, w=0.1mm)'; ...
       cc1,'冷却通道 前半段 (水)'; ...
       cc2,'冷却通道 后半段 (混合)'; ...
       ccp,'收集管 cp (下层)'; ...
       cum,'上层集流管 um (w=0.05mm)'; ...
       cv, '垂直支路 (矩形截面, w=0.05mm)'; ...
       cj, 'T型三通 (两流体汇合点)'};
for i = 1:size(leg,1)
    y_leg = ly0 + 22*(i-1);
    fill([lx lx+18 lx+18 lx],[y_leg y_leg y_leg+14 y_leg+14],leg{i,1},'EdgeColor','k');
    text(lx+24, y_leg+7, leg{i,2},'FontSize',8,'Vertical','middle');
end

%% ===== 12. 标题 =====
text(x0+num*(xl+gap)/2, y0-32, ...
    '双进口Z型并行微通道 几何示意图 (上下层Z型 + 垂直汇入)', ...
    'FontSize',14,'FontWeight','bold','Horizontal','center');

%% ===== 13. 流通路径 =====
xs = [x0+xl/2, x0+xl/2, x0+(num-1)*(xl+gap)+xl/2, x0+(num-1)*(xl+gap)+xl/2];
ys = [y_dp+wlm/2, y0+yl/2, y0+yl/2, y_cp+wlm/2];
plot(xs, ys, '--','Color',[0.4 0.4 0.4],'LineWidth',1);
text(x0+xl/2, y_dp+wlm/2-14, '①','FontSize',9,'FontWeight','bold');
text(x0+(num-1)*(xl+gap)/2, y0+yl/2-14, '②','FontSize',9,'FontWeight','bold');
text(x0+(num-1)*(xl+gap)+xl/2, (y0+yl/2+y_cp+wlm/2)/2, '③','FontSize',9,'FontWeight','bold');
text(x0+num*(xl+gap)/2-xl, y0-8, ...
    '①进口1→②沿dp分配→③通道前半段→④T型汇合→⑤通道后半段→⑥cp收集→⑦出口',...
    'FontSize',9,'Color',[0.4 0.4 0.4],'Horizontal','center');

% 上层Z型路径
xs2 = [x0+num*(xl+gap)-xl/2, x0+num*(xl+gap)-xl/2, x0+xl/2, x0+xl/2];
ys2 = [y_um+wlm/2, y_cp, y_cp, y0+yl/2];
plot(xs2, ys2, ':','Color',cum,'LineWidth',1);
text(x0+num*(xl+gap)-xl/2-10, y_um+wlm/2-5, 'ⓐ','FontSize',9,'FontWeight','bold','Color',cum);
text(x0+num*(xl+gap)/2, y_cp-5, 'ⓑ','FontSize',9,'FontWeight','bold','Color',cum);
text(x0+xl/2, y0+yl/2-5, 'ⓒ','FontSize',9,'FontWeight','bold','Color',cum);
text(x0+num*(xl+gap)/2-xl, y_um-12, ...
    'ⓐ进口2→ⓑ沿um分配→ⓒ垂直汇入T型节点',...
    'FontSize',8,'Color',cum,'Horizontal','center');

end
