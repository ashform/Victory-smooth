// Offline ETL event headers only. No injection, session control or game access.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <evntrace.h>
#include <evntcons.h>
#include <map>
#include <tuple>
#include <cstdio>

static const GUID dxgi = {0xca11c036, 0x0102, 0x4a2d, {0xa6,0xad,0xf0,0x3c,0xfe,0xd5,0xd3,0xc9}};
static const GUID dxgk = {0x802ec45a, 0x1e99, 0x4b83, {0x99,0x20,0x87,0xc9,0x82,0x77,0xba,0x9d}};
struct Count { unsigned long long count=0; LONGLONG first=0,last=0; };
using Key = std::tuple<int,USHORT,UCHAR,ULONG,ULONG>;
static std::map<Key,Count> counts;
static unsigned long long all=0;
static void WINAPI record(EVENT_RECORD* event) {
    ++all;
    const auto& header=event->EventHeader;
    const int provider=IsEqualGUID(header.ProviderId,dxgi)?1:IsEqualGUID(header.ProviderId,dxgk)?2:0;
    if(!provider)return;
    auto& value=counts[{provider,header.EventDescriptor.Id,header.EventDescriptor.Version,header.ProcessId,header.ThreadId}];
    if(!value.count)value.first=header.TimeStamp.QuadPart;
    ++value.count;value.last=header.TimeStamp.QuadPart;
}
int wmain(int argc,wchar_t** argv) {
    if(argc!=2){std::fputs("Usage: Trace-Coverage.exe trace.etl\n",stderr);return 2;}
    EVENT_TRACE_LOGFILEW input{};input.LogFileName=argv[1];
    input.ProcessTraceMode=PROCESS_TRACE_MODE_EVENT_RECORD|PROCESS_TRACE_MODE_RAW_TIMESTAMP;
    input.EventRecordCallback=record;
    TRACEHANDLE handle=OpenTraceW(&input);
    if(handle==INVALID_PROCESSTRACE_HANDLE){std::fprintf(stderr,"OpenTrace error %lu\n",GetLastError());return 1;}
    ULONG status=ProcessTrace(&handle,1,nullptr,nullptr);CloseTrace(handle);
    if(status!=ERROR_SUCCESS){std::fprintf(stderr,"ProcessTrace error %lu\n",status);return 1;}
    std::printf("provider,event_id,version,pid,tid,count,first_raw,last_raw\n");
    for(const auto& pair:counts){const auto& key=pair.first;const auto& value=pair.second;
        std::printf("%s,%u,%u,%lu,%lu,%llu,%lld,%lld\n",std::get<0>(key)==1?"DXGI":"DxgKrnl",std::get<1>(key),std::get<2>(key),std::get<3>(key),std::get<4>(key),value.count,value.first,value.last);
    }
    std::fprintf(stderr,"all_events=%llu events_lost=%lu buffers_lost=%lu\n",all,input.LogfileHeader.EventsLost,input.LogfileHeader.BuffersLost);
    return 0;
}
