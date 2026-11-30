// Independent D3D12 timing calibration. No game files, settings or saves.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d12.h>
#include <dxgi1_6.h>
#include <d3dcompiler.h>
#include <wrl/client.h>
#include <filesystem>
#include <fstream>
#include <stdexcept>
#include <string>
#include <cstdio>
#include <algorithm>
using Microsoft::WRL::ComPtr;
static bool running=true;
static void check(HRESULT hr) { if(FAILED(hr)) { char b[64];std::snprintf(b,sizeof(b),"HRESULT 0x%08lx",(unsigned long)hr);throw std::runtime_error(b); } }
static long long qpc() { LARGE_INTEGER t;QueryPerformanceCounter(&t);return t.QuadPart; }
static unsigned long long cpuTicks() { FILETIME c,e,k,u;check(GetThreadTimes(GetCurrentThread(),&c,&e,&k,&u)?S_OK:E_FAIL);return ((unsigned long long)k.dwHighDateTime<<32)+k.dwLowDateTime+((unsigned long long)u.dwHighDateTime<<32)+u.dwLowDateTime; }
static LRESULT CALLBACK windowProc(HWND h,UINT m,WPARAM w,LPARAM l) { if(m==WM_DESTROY){running=false;return 0;}return DefWindowProcW(h,m,w,l); }

int wmain(int argc,wchar_t** argv) {
 try {
    if(argc!=3&&argc!=4) throw std::runtime_error("Usage: Profiler-Probe.exe output-directory go-file [fixed-iterations]");
    const std::filesystem::path out(argv[1]), go(argv[2]);
    std::filesystem::create_directories(out);
    if(std::filesystem::exists(out/L"truth.csv")) throw std::runtime_error("Refusing to overwrite calibration evidence");
    LARGE_INTEGER frequency;QueryPerformanceFrequency(&frequency);
    std::ofstream ready(out/L"ready.txt");ready<<GetCurrentProcessId()<<"\n";ready.close();
    const auto waitStart=qpc();
    while(!std::filesystem::exists(go)) { if((qpc()-waitStart)/(double)frequency.QuadPart>60) throw std::runtime_error("Calibration start signal timed out");Sleep(20); }
    check(SetThreadDescription(GetCurrentThread(),L"Profiler-Probe-Main"));
    WNDCLASSW wc{};wc.lpfnWndProc=windowProc;wc.hInstance=GetModuleHandleW(nullptr);wc.lpszClassName=L"VIctoryProfilerCalibration";
    RegisterClassW(&wc);
    HWND hwnd=CreateWindowW(wc.lpszClassName,L"Profiler calibration - closes automatically",WS_OVERLAPPEDWINDOW,64,64,480,270,nullptr,nullptr,wc.hInstance,nullptr);
    if(!hwnd) throw std::runtime_error("Cannot create calibration window");
    ShowWindow(hwnd,SW_SHOWNOACTIVATE);
    SetWindowPos(hwnd,HWND_TOPMOST,64,64,480,270,SWP_NOACTIVATE|SWP_SHOWWINDOW);
    ComPtr<IDXGIFactory6> factory;check(CreateDXGIFactory1(IID_PPV_ARGS(&factory)));
    ComPtr<IDXGIAdapter1> adapter;DXGI_ADAPTER_DESC1 adapterDesc{};
    for(UINT n=0;;++n) { ComPtr<IDXGIAdapter1> next;if(factory->EnumAdapters1(n,&next)==DXGI_ERROR_NOT_FOUND)break;DXGI_ADAPTER_DESC1 d{};check(next->GetDesc1(&d));if(d.VendorId==0x1002&&d.DeviceId==0x747e){adapter=next;adapterDesc=d;break;} }
    if(!adapter) throw std::runtime_error("Expected RX 7800 XT was not found");
    ComPtr<ID3D12Device> device;check(D3D12CreateDevice(adapter.Get(),D3D_FEATURE_LEVEL_12_0,IID_PPV_ARGS(&device)));
    D3D12_COMMAND_QUEUE_DESC qdesc{};qdesc.Type=D3D12_COMMAND_LIST_TYPE_DIRECT;
    ComPtr<ID3D12CommandQueue> queue;check(device->CreateCommandQueue(&qdesc,IID_PPV_ARGS(&queue)));
    UINT64 gpuFrequency=0,gpuAnchor=0,cpuAnchor=0;check(queue->GetTimestampFrequency(&gpuFrequency));check(queue->GetClockCalibration(&gpuAnchor,&cpuAnchor));
    BOOL tearing=FALSE;factory->CheckFeatureSupport(DXGI_FEATURE_PRESENT_ALLOW_TEARING,&tearing,sizeof(tearing));
    DXGI_SWAP_CHAIN_DESC1 swapDesc{};swapDesc.Width=480;swapDesc.Height=270;swapDesc.Format=DXGI_FORMAT_R8G8B8A8_UNORM;swapDesc.SampleDesc.Count=1;swapDesc.BufferUsage=DXGI_USAGE_RENDER_TARGET_OUTPUT;swapDesc.BufferCount=2;swapDesc.SwapEffect=DXGI_SWAP_EFFECT_FLIP_DISCARD;swapDesc.Flags=tearing?DXGI_SWAP_CHAIN_FLAG_ALLOW_TEARING:0;
    ComPtr<IDXGISwapChain1> swap1;check(factory->CreateSwapChainForHwnd(queue.Get(),hwnd,&swapDesc,nullptr,nullptr,&swap1));
    ComPtr<IDXGISwapChain3> swap;check(swap1.As(&swap));factory->MakeWindowAssociation(hwnd,DXGI_MWA_NO_ALT_ENTER);
    D3D12_DESCRIPTOR_HEAP_DESC hd{};hd.Type=D3D12_DESCRIPTOR_HEAP_TYPE_RTV;hd.NumDescriptors=2;
    ComPtr<ID3D12DescriptorHeap> rtvs;check(device->CreateDescriptorHeap(&hd,IID_PPV_ARGS(&rtvs)));
    const auto stride=device->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_RTV);
    ComPtr<ID3D12Resource> backs[2];
    for(UINT n=0;n<2;++n) { check(swap->GetBuffer(n,IID_PPV_ARGS(&backs[n])));auto h=rtvs->GetCPUDescriptorHandleForHeapStart();h.ptr+=n*stride;device->CreateRenderTargetView(backs[n].Get(),nullptr,h); }
    D3D12_ROOT_PARAMETER parameters[2]{};parameters[0].ParameterType=D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;parameters[0].Constants.Num32BitValues=2;parameters[0].Constants.ShaderRegister=0;
    parameters[1].ParameterType=D3D12_ROOT_PARAMETER_TYPE_UAV;parameters[1].Descriptor.ShaderRegister=0;
    D3D12_ROOT_SIGNATURE_DESC rs{};rs.NumParameters=2;rs.pParameters=parameters;
    ComPtr<ID3DBlob> rootBlob,errors;check(D3D12SerializeRootSignature(&rs,D3D_ROOT_SIGNATURE_VERSION_1,&rootBlob,&errors));
    ComPtr<ID3D12RootSignature> root;check(device->CreateRootSignature(0,rootBlob->GetBufferPointer(),rootBlob->GetBufferSize(),IID_PPV_ARGS(&root)));
    const char shader[]=R"(cbuffer Params:register(b0){uint iterations;uint seed;} RWByteAddressBuffer result:register(u0); [numthreads(64,1,1)] void main(uint3 id:SV_DispatchThreadID){uint x=id.x+seed;[loop]for(uint i=0;i<iterations;++i){x=(x^(x>>13))*1664525u+1013904223u;}result.Store(id.x*4,x);})";
    ComPtr<ID3DBlob> cs;check(D3DCompile(shader,sizeof(shader)-1,nullptr,nullptr,nullptr,"main","cs_5_1",D3DCOMPILE_OPTIMIZATION_LEVEL3,0,&cs,&errors));
    D3D12_COMPUTE_PIPELINE_STATE_DESC ps{};ps.pRootSignature=root.Get();ps.CS={cs->GetBufferPointer(),cs->GetBufferSize()};
    ComPtr<ID3D12PipelineState> pipeline;check(device->CreateComputePipelineState(&ps,IID_PPV_ARGS(&pipeline)));
    D3D12_HEAP_PROPERTIES heap{};heap.Type=D3D12_HEAP_TYPE_DEFAULT;
    D3D12_RESOURCE_DESC buffer{};buffer.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;buffer.Width=65536;buffer.Height=1;buffer.DepthOrArraySize=1;buffer.MipLevels=1;buffer.SampleDesc.Count=1;buffer.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;buffer.Flags=D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;
    ComPtr<ID3D12Resource> result;check(device->CreateCommittedResource(&heap,D3D12_HEAP_FLAG_NONE,&buffer,D3D12_RESOURCE_STATE_UNORDERED_ACCESS,nullptr,IID_PPV_ARGS(&result)));
    heap.Type=D3D12_HEAP_TYPE_READBACK;buffer.Width=16;buffer.Flags=D3D12_RESOURCE_FLAG_NONE;
    ComPtr<ID3D12Resource> readback;check(device->CreateCommittedResource(&heap,D3D12_HEAP_FLAG_NONE,&buffer,D3D12_RESOURCE_STATE_COPY_DEST,nullptr,IID_PPV_ARGS(&readback)));
    D3D12_QUERY_HEAP_DESC qh{};qh.Type=D3D12_QUERY_HEAP_TYPE_TIMESTAMP;qh.Count=2;
    ComPtr<ID3D12QueryHeap> queries;check(device->CreateQueryHeap(&qh,IID_PPV_ARGS(&queries)));
    ComPtr<ID3D12CommandAllocator> allocator;check(device->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT,IID_PPV_ARGS(&allocator)));
    ComPtr<ID3D12GraphicsCommandList> list;check(device->CreateCommandList(0,D3D12_COMMAND_LIST_TYPE_DIRECT,allocator.Get(),nullptr,IID_PPV_ARGS(&list)));check(list->Close());
    ComPtr<ID3D12Fence> fence;check(device->CreateFence(0,D3D12_FENCE_FLAG_NONE,IID_PPV_ARGS(&fence)));
    HANDLE event=CreateEventW(nullptr,FALSE,FALSE,nullptr);if(!event)throw std::runtime_error("Cannot create fence event");
    UINT64 fenceValue=0;unsigned frame=0;
    std::ofstream meta(out/L"metadata.json");meta<<"{\"pid\":"<<GetCurrentProcessId()<<",\"tid\":"<<GetCurrentThreadId()<<",\"qpc_frequency\":"<<frequency.QuadPart<<",\"gpu_frequency\":"<<gpuFrequency<<",\"gpu_anchor\":"<<gpuAnchor<<",\"cpu_anchor\":"<<cpuAnchor<<",\"vendor\":4098,\"device\":"<<adapterDesc.DeviceId<<",\"phase_seconds\":4}";meta.close();
    std::ofstream csv(out/L"truth.csv");csv<<"phase,frame,start_qpc,submit_qpc,present_end_qpc,wait_end_qpc,cpu_on_ms,gpu_start,gpu_end,gpu_ms,present_hr\n";
    auto draw=[&](const char* phase,UINT iterations,int delay)->double {
        MSG msg;while(PeekMessageW(&msg,nullptr,0,0,PM_REMOVE)){TranslateMessage(&msg);DispatchMessageW(&msg);}if(!running)return 0;
        const auto start=qpc();const auto cpuStart=cpuTicks();
        if(delay==1)Sleep(25);
        if(delay==2){const auto until=qpc()+frequency.QuadPart/40;while(qpc()<until){YieldProcessor();}}
        check(allocator->Reset());check(list->Reset(allocator.Get(),pipeline.Get()));
        auto index=swap->GetCurrentBackBufferIndex();D3D12_RESOURCE_BARRIER b{};b.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;b.Transition.pResource=backs[index].Get();b.Transition.Subresource=D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;b.Transition.StateBefore=D3D12_RESOURCE_STATE_PRESENT;b.Transition.StateAfter=D3D12_RESOURCE_STATE_RENDER_TARGET;list->ResourceBarrier(1,&b);
        list->EndQuery(queries.Get(),D3D12_QUERY_TYPE_TIMESTAMP,0);
        auto rtv=rtvs->GetCPUDescriptorHandleForHeapStart();rtv.ptr+=index*stride;
        float colour[4]={delay==2?.3f:.05f,iterations?.3f:.05f,delay==1?.3f:.05f,1};list->ClearRenderTargetView(rtv,colour,0,nullptr);
        if(iterations){UINT values[2]={iterations,frame};list->SetComputeRootSignature(root.Get());list->SetComputeRoot32BitConstants(0,2,values,0);list->SetComputeRootUnorderedAccessView(1,result->GetGPUVirtualAddress());list->Dispatch(256,1,1);D3D12_RESOURCE_BARRIER u{};u.Type=D3D12_RESOURCE_BARRIER_TYPE_UAV;u.UAV.pResource=result.Get();list->ResourceBarrier(1,&u);}
        list->EndQuery(queries.Get(),D3D12_QUERY_TYPE_TIMESTAMP,1);list->ResolveQueryData(queries.Get(),D3D12_QUERY_TYPE_TIMESTAMP,0,2,readback.Get(),0);
        std::swap(b.Transition.StateBefore,b.Transition.StateAfter);list->ResourceBarrier(1,&b);check(list->Close());
        const auto submit=qpc();ID3D12CommandList* lists[]={list.Get()};queue->ExecuteCommandLists(1,lists);
        const auto present=swap->Present(0,tearing?DXGI_PRESENT_ALLOW_TEARING:0);check(present);const auto presentEnd=qpc();
        check(queue->Signal(fence.Get(),++fenceValue));check(fence->SetEventOnCompletion(fenceValue,event));if(WaitForSingleObject(event,5000)!=WAIT_OBJECT_0)throw std::runtime_error("GPU fence timeout");
        const auto waitEnd=qpc();const auto cpuEnd=cpuTicks();
        UINT64* ticks=nullptr;D3D12_RANGE range{0,16};check(readback->Map(0,&range,reinterpret_cast<void**>(&ticks)));const auto t0=ticks[0],t1=ticks[1];D3D12_RANGE noWrite{0,0};readback->Unmap(0,&noWrite);
        const double gpuMs=1000.0*(t1-t0)/gpuFrequency;
        csv<<phase<<','<<frame++<<','<<start<<','<<submit<<','<<presentEnd<<','<<waitEnd<<','<<(cpuEnd-cpuStart)/10000.0<<','<<t0<<','<<t1<<','<<gpuMs<<','<<(long)present<<'\n';csv.flush();return gpuMs;
    };
    UINT iterations=argc==4?static_cast<UINT>(std::stoul(argv[3])):4096;
    if(!iterations||iterations>1048576)throw std::runtime_error("Invalid calibration iteration count");
    while(running){const auto ms=draw("calibrate",iterations,0);if(argc==4||ms>=12||iterations>=1048576)break;iterations*=2;}
    const char* phases[]={"sleep","cpu_busy","gpu_busy"};
    for(int p=0;p<3&&running;++p){SetWindowTextW(hwnd,p==0?L"Profiler: CPU sleeping":p==1?L"Profiler: CPU busy":L"Profiler: GPU busy");const auto end=qpc()+4*frequency.QuadPart;while(running&&qpc()<end)draw(phases[p],p==2?iterations:0,p==0?1:p==1?2:0);}
    check(queue->GetClockCalibration(&gpuAnchor,&cpuAnchor));std::ofstream end(out/L"end.json");end<<"{\"completed\":"<<(running?"true":"false")<<",\"frames\":"<<frame<<",\"gpu_iterations\":"<<iterations<<",\"end_qpc\":"<<qpc()<<",\"gpu_anchor\":"<<gpuAnchor<<",\"cpu_anchor\":"<<cpuAnchor<<"}";end.close();
    const bool completed=running;CloseHandle(event);DestroyWindow(hwnd);std::puts("Calibration workload finished.");return completed?0:3;
 }catch(const std::exception& e){std::fprintf(stderr,"%s\n",e.what());return 1;}
}
