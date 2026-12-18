% 1. Array & Simulation Parameters
N = 32;                  % 32x32 pixel sensor array
num_frames = 1000;       % Number of temporal frames
alpha = 0.05;            % Base crosstalk coupling strength
gamma = 2.5;             % Power-law decay exponent (smaller = longer range)
kernel_radius = 15;      % Spatial cutoff radius in pixels (up to N-1)
sigma_shot = 1.0;        % Continuous-variable quantum shot noise std dev
sigma_elec = 0.15;       % Independent classical readout electronic noise std dev

% 2. Build the 2D Power-Law Crosstalk Kernel
[dx, dy] = meshgrid(-kernel_radius:kernel_radius, -kernel_radius:kernel_radius);
R = sqrt(dx.^2 + dy.^2);

% Power-law decay for r > 0; center pixel (r = 0) set to 1
K = zeros(size(R));
mask = (R > 0);
K(mask) = alpha * (R(mask) .^ (-gamma));
K(~mask) = 1.0;

% Normalize kernel by Frobenius (L2) norm to preserve unit noise variance per pixel
K = K / norm(K, 'fro');

% 3. Generate Uncorrelated Continuous-Variable Quantum Frames
% Zero-mean Gaussian representing homodyne quadrature fluctuations
raw_quantum_frames = sigma_shot * randn(N, N, num_frames);

% 4. Inject Long-Range Spatial Crosstalk via Padded 2D Convolution
crosstalk_frames = zeros(N, N, num_frames);
pad_size = kernel_radius;

% Precompute FFT of the kernel for fast O(N log N) spatial convolution
padded_rows = N + 2 * pad_size;
padded_cols = N + 2 * pad_size;
K_fft = fft2(K, padded_rows, padded_cols);

for t = 1:num_frames
    % Symmetric boundary padding prevents edge variance drop-off
    padded_frame = padarray(raw_quantum_frames(:, :, t), [pad_size, pad_size], 'symmetric');

    % Convolve in frequency domain and crop back to the valid NxN sensor region
    conv_full = real(ifft2(fft2(padded_frame) .* K_fft));
    crosstalk_frames(:, :, t) = conv_full(2*pad_size + 1 : 2*pad_size + N, ...
                                          2*pad_size + 1 : 2*pad_size + N);
end

% 5. Add Uncorrelated Readout Electronic Noise (Post-Crosstalk)
electronic_noise = sigma_elec * randn(N, N, num_frames);
final_frames = crosstalk_frames + electronic_noise;

% 6. Quick Verification: Check Spatial Autocorrelation Along Center Row
center_row = squeeze(final_frames(round(N/2), :, :));
spatial_corr = corr(center_row');

