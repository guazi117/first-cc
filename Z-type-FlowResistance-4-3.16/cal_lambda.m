function [Re,lambda] = cal_lambda(Re,F)
    if Re<=2000
        lambda = F*64/Re;
    else
        lambda = 0.3164/(Re^0.25);
    end
end
