% 1. Array & Simulation Parameters
N = 32;                  % 32x32 pixel sensor array
num_frames = 1000;       % Number of temporal frames
alpha = 0.05;            % Base crosstalk coupling strength
gamma = 2.5;             % Power-law decay exponent (smaller = longer range)
kernel_radius = 15;      % Spatial cutoff radius in pixels (up to N-1)
sigma_shot = 1.0;        % Continuous-variable quantum shot noise std dev
sigma_elec = 0.15;       % Independent classical readout electronic noise std dev

% Ensure Octave prints arrays cleanly in non-interactive logs
page_screen_output(0);
page_output_immediately(1);

% 2. Build the 2D Power-Law Crosstalk Kernel
[dx, dy] = meshgrid(-kernel_radius:kernel_radius, -kernel_radius:kernel_radius);
R = sqrt(dx.^2 + dy.^2);

K = zeros(size(R));
mask = (R > 0);
K(mask) = alpha * (R(mask) .^ (-gamma));
K(~mask) = 1.0;

% Normalize kernel by Frobenius (L2) norm to preserve unit noise variance per pixel
K = K / norm(K, 'fro');

% 3. Generate Uncorrelated Continuous-Variable Quantum Frames
raw_quantum_frames = sigma_shot * randn(N, N, num_frames);

% 4. Inject Long-Range Spatial Crosstalk via Symmetric Padding + 2D Convolution
crosstalk_frames = zeros(N, N, num_frames);
pad_size = min(kernel_radius, N - 1);

% Symmetric mirror indices for Octave compatibility (no 'padarray' needed)
mirror_idx = [pad_size:-1:1, 1:N, N:-1:(N - pad_size + 1)];
padded_len = length(mirror_idx);
center_idx = pad_size + (1:N);

for t = 1:num_frames
    padded_frame = raw_quantum_frames(mirror_idx, mirror_idx, t);
    conv_padded = conv2(padded_frame, K, 'same');
    crosstalk_frames(:, :, t) = conv_padded(center_idx, center_idx);
end

% 5. Add Uncorrelated Readout Electronic Noise (Post-Crosstalk)
electronic_noise = sigma_elec * randn(N, N, num_frames);
final_frames = crosstalk_frames + electronic_noise;

% 6. Verification & Summary Output
center_row = squeeze(final_frames(round(N / 2), :, :));
spatial_corr = corr(center_row');

empirical_std = std(final_frames(:));
off_diag_mask = ~eye(N);
mean_off_diag_corr = mean(spatial_corr(off_diag_mask));
max_off_diag_corr = max(abs(spatial_corr(off_diag_mask)));

fprintf('Simulation complete: %dx%d array, %d frames\n', N, N, num_frames);
fprintf('Empirical overall std dev: %.4f\n', empirical_std);
fprintf('Center-row mean off-diagonal correlation: %.4f\n', mean_off_diag_corr);
fprintf('Center-row max |off-diagonal correlation|: %.4f\n', max_off_diag_corr);
