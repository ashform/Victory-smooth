use super::*;

#[test]
fn copy_ranges_keep_holes_source_order_and_bank_boundaries() {
    let mut ranges = CopyRanges::default();
    // Mixed main/raw rows: the absent index 6 is a CBV made in place.
    let indices = [4, 5, 7, 36, 39, 38];
    for (i, index) in indices.into_iter().enumerate() {
        ranges.add(index, D3D12_CPU_DESCRIPTOR_HANDLE { ptr: 1000 + index as usize * 32 }, D3D12_CPU_DESCRIPTOR_HANDLE { ptr: 2000 + i * 64 });
    }
    assert_eq!(ranges.sizes, [2, 1, 1, 1, 1]);
    assert_eq!(ranges.dest.iter().map(|d| d.ptr).collect::<Vec<_>>(), [1128, 1224, 2152, 2248, 2216]);
    assert_eq!(ranges.sources.iter().map(|s| s.ptr).collect::<Vec<_>>(), [2000, 2064, 2128, 2192, 2256, 2320]);
    assert_eq!(ranges.sizes.iter().sum::<u32>(), ranges.sources.len() as u32);
    ranges.clear();
    ranges.add(0, D3D12_CPU_DESCRIPTOR_HANDLE { ptr: 32 }, D3D12_CPU_DESCRIPTOR_HANDLE { ptr: 64 });
    assert_eq!(ranges.sizes, [1], "a new table cannot extend a previous range");
}

#[test]
fn copy_scope_preserves_outer_cache_and_ends_on_unwind() {
    assert!(copy_recording_allowed(12));
    let failed = std::panic::catch_unwind(|| {
        let outer = CopyRecording::enter(12, true);
        assert!(outer.0 && copy_recording_allowed(12));
        assert!(!copy_recording_allowed(13));
        {
            let nested = CopyRecording::enter(13, true);
            assert!(!nested.0);
        }
        assert!(!copy_recording_allowed(13), "nested exit must preserve the outer scope");
        assert!(std::thread::spawn(|| copy_recording_allowed(13)).join().unwrap());
        panic!("scope unwind");
    });
    assert!(failed.is_err());
    assert!(copy_recording_allowed(13));
    assert!(!CopyRecording::enter(13, false).0);
    assert!(copy_recording_allowed(12));
}

// A real CPU-only cache and upload resource, avoiding title assets. The
// separate raw-view test covers creation from title records; these fixtures
// exercise descriptor copying, CBV holes and keeping resources alive.
fn cached_input(recording: u64) -> (ID3D12Resource, [[u32; 3]; 2]) {
    let host = host().expect("explicit D3D12 adapter required");
    let (input, data) = host.upload_buffer(256).expect("upload buffer");
    // SAFETY: mapping holds 64 u32s and the GPU has not used it yet.
    unsafe {
        for i in 0..64 { data.cast::<u32>().add(i).write(i as u32 + 1); }
    }
    let words = [[VIEW_TAG, 0xffff_ff01, 0], [VIEW_TAG, 0xffff_ff02, 0]];
    LIST_VIEWS.with(|cache| {
        let mut cache = cache.borrow_mut();
        let views = ListViews::new().unwrap();
        assert!(LIST_COPY_RECORDING.get().is_none());
        *cache = Some(views);
        let views = cache.as_mut().unwrap();
        views.recording = recording;
        for (i, key) in words.into_iter().enumerate() {
            let at = i as u32 * 2;
            let desc = D3D12_SHADER_RESOURCE_VIEW_DESC {
                Format: DXGI_FORMAT_R32_UINT,
                ViewDimension: D3D12_SRV_DIMENSION_BUFFER,
                Shader4ComponentMapping: D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING,
                Anonymous: D3D12_SHADER_RESOURCE_VIEW_DESC_0 { Buffer: D3D12_BUFFER_SRV {
                    FirstElement: 4 + i as u64 * 4, NumElements: 8, ..Default::default()
                } },
            };
            // SAFETY: descriptors are in our cache and input is live.
            unsafe {
                host.device.CreateShaderResourceView(&input, Some(&desc), views.slot(at));
                let raw = D3D12_SHADER_RESOURCE_VIEW_DESC {
                    Format: DXGI_FORMAT_R32_TYPELESS,
                    Anonymous: D3D12_SHADER_RESOURCE_VIEW_DESC_0 { Buffer: D3D12_BUFFER_SRV {
                        FirstElement: 4, NumElements: 8, Flags: D3D12_BUFFER_SRV_FLAG_RAW, ..Default::default()
                    } },
                    ..desc
                };
                host.device.CreateShaderResourceView(&input, Some(&raw), views.slot(at + 1));
            }
            views.made.insert(key, ListView {
                view: View::Shader(0, None), at, twin: i == 0, kept: Some(input.clone()),
                listed: Listed { kind: None, texture: false, ready: (0, 0, false), tabled: None },
            });
        }
    });
    (input, words)
}

#[test]
#[ignore = "requires an explicitly selected D3D12 adapter"]
fn copied_list_tables_execute_with_cbv_holes_and_raw_twins() {
    use windows::core::{Interface, s};
    use windows::Win32::Foundation::{CloseHandle, WAIT_OBJECT_0};
    use windows::Win32::System::Threading::{CreateEventW, WaitForSingleObject};
    let host = host().expect("D3D12 device");
    let heap = HostHeap::new(false, 4).unwrap();
    let recording = u64::MAX - 30;
    let (input, words) = cached_input(recording);
    // Force an intermediate 256-entry flush and read both ends on the GPU.
    const LAST: u32 = 300;
    let first = heap.dynamic(2 * (LAST + 1)).unwrap();
    let (constant, mapped) = host.upload_buffer(256).unwrap();
    let (output, result) = host.shared_buffer(256).unwrap();
    // SAFETY: mapped allocation, not in use by the GPU yet.
    unsafe { mapped.cast::<u32>().write(0x1234_5678) };
    let raw = heap.raw != 0;
    let code = crate::host::compile(&format!(r#"
Buffer<uint> a : register(t0); Buffer<uint> b : register(t1);
ByteAddressBuffer r : register(t2); cbuffer C : register(b0) {{ uint c; }}
RWByteAddressBuffer output : register(u0);
[RootSignature("DescriptorTable(SRV(t0,numDescriptors=1,offset=0),CBV(b0,numDescriptors=1,offset=1),SRV(t1,numDescriptors=1,offset={LAST})),DescriptorTable(SRV(t2,numDescriptors=1)),UAV(u0)")]
[numthreads(1,1,1)] void main() {{
 output.Store(0,a[0]); output.Store(4,b[1]); output.Store(8,{}); output.Store(12,c);
}}
"#, if raw { "r.Load(4)" } else { "0" }), s!("main"), s!("cs_5_1")).expect("test shader");
    let mut scratch = ListedCopies::default();
    // SAFETY: all objects and descriptors are owned by this test and stay
    // live until the queue's fence completes; output is mapped after that.
    unsafe {
        let root: ID3D12RootSignature = host.device.CreateRootSignature(0, &code).unwrap();
        let pipeline: ID3D12PipelineState = host.device.CreateComputePipelineState(&D3D12_COMPUTE_PIPELINE_STATE_DESC {
            pRootSignature: std::mem::transmute_copy(&root),
            CS: D3D12_SHADER_BYTECODE { pShaderBytecode: code.as_ptr().cast(), BytecodeLength: code.len() },
            ..Default::default()
        }).unwrap();
        let queue: ID3D12CommandQueue = host.device.CreateCommandQueue(&D3D12_COMMAND_QUEUE_DESC::default()).unwrap();
        let fence: ID3D12Fence = host.device.CreateFence(0, D3D12_FENCE_FLAG_NONE).unwrap();
        let event = CreateEventW(None, false, false, None).unwrap();
        for (run, enabled) in [false, true].into_iter().enumerate() {
            let at = first + run as u32 * (LAST + 1);
            heap.constant_at(at + 1, &constant, constant.GetGPUVirtualAddress(), 16);
            {
                let mut batch = scratch.begin(&heap, recording, enabled);
                for k in (0..=LAST).filter(|&k| k != 1) {
                    assert!(batch.make_listed(words[usize::from(k == LAST)], at + k).is_some());
                }
                assert!(heap.kept_in(at).is_some(), "resources are retained before publishing copies");
                if enabled {
                    assert!(!copy_recording_allowed(recording - 1));
                    assert!(heap.make_listed(recording - 1, words[0], at).is_none());
                }
            }
            assert!(copy_recording_allowed(recording - 1));
            assert!(scratch.copies.is_empty() && scratch.ranges.sources.is_empty());
            assert_eq!(heap.kept_in(at).unwrap().as_raw(), input.as_raw());
            if raw {
                assert!(heap.twins[at as usize].load(std::sync::atomic::Ordering::Relaxed));
                assert!(!heap.twins[(at + LAST) as usize].load(std::sync::atomic::Ordering::Relaxed));
            }
            std::ptr::write_bytes(result, 0, 16);
            let allocator: ID3D12CommandAllocator = host.device.CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT).unwrap();
            let list: ID3D12GraphicsCommandList = host.device.CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, &allocator, &pipeline).unwrap();
            list.SetComputeRootSignature(&root);
            list.SetDescriptorHeaps(&[Some(heap.heap.clone())]);
            let start = heap.heap.GetGPUDescriptorHandleForHeapStart().ptr;
            let table = |slot: u32| D3D12_GPU_DESCRIPTOR_HANDLE { ptr: start + u64::from(slot) * u64::from(heap.step) };
            list.SetComputeRootDescriptorTable(0, table(at));
            list.SetComputeRootDescriptorTable(1, table(if raw { heap.raw + at } else { at }));
            list.SetComputeRootUnorderedAccessView(2, output.GetGPUVirtualAddress());
            list.Dispatch(1, 1, 1);
            list.Close().unwrap();
            queue.ExecuteCommandLists(&[Some(list.cast().unwrap())]);
            queue.Signal(&fence, run as u64 + 1).unwrap();
            fence.SetEventOnCompletion(run as u64 + 1, event).unwrap();
            assert_eq!(WaitForSingleObject(event, 10_000), WAIT_OBJECT_0);
            let actual = std::slice::from_raw_parts(result.cast::<u32>(), 4);
            assert_eq!(actual, [5, 10, if raw { 6 } else { 0 }, 0x1234_5678], "batch={enabled}");
        }
        CloseHandle(event).unwrap();
        assert!(host.device.GetDeviceRemovedReason().is_ok());
    }
    heap.release(first, 2 * (LAST + 1));
    LIST_VIEWS.with(|cache| *cache.borrow_mut() = None);
    eprintln!("GPU descriptor copy execution passed: immediate and batched, raw_twins={raw}");
}

#[test]
#[ignore = "native CPU timing; run with the game closed and selected adapter"]
fn listed_copy_batch_cpu_benchmark() {
    let heap = HostHeap::new(false, 4).expect("D3D12 heap");
    let recording = u64::MAX - 31;
    let (_input, words) = cached_input(recording);
    let first = heap.dynamic(300).unwrap();
    let mut scratch = ListedCopies::default();
    for n in [1, 8, 32, 128, 300] {
        for pair in 0..3 {
            for enabled in if pair % 2 == 0 { [false, true] } else { [true, false] } {
                let iterations = 1000;
                let began = std::time::Instant::now();
                for _ in 0..iterations {
                    let mut batch = scratch.begin(&heap, recording, enabled);
                    for k in 0..n {
                        std::hint::black_box(batch.make_listed(words[(k % 2) as usize], first + k)).unwrap();
                    }
                }
                eprintln!("descriptor_batch_bench entries={n} pair={pair} enabled={enabled} iterations={iterations} ns_per_table={:.1}", began.elapsed().as_nanos() as f64 / f64::from(iterations));
            }
        }
    }
    heap.release(first, 300);
    LIST_VIEWS.with(|cache| *cache.borrow_mut() = None);
}
