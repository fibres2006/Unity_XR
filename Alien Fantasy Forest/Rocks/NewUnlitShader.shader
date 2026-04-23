Shader "Universal Render Pipeline/Custom/FluorescentSurface"
{
    Properties
    {
        // 基础属性
        [Header(基础设置)]
        [MainTexture] _BaseMap("基础贴图", 2D) = "white" {}
        [MainColor] _BaseColor("基础颜色", Color) = (1,1,1,1)
        
        // 荧光效果
        [Header(荧光效果)]
        _FluorescentColor("荧光颜色", Color) = (0,1,0,1)
        _FluorescentIntensity("荧光强度", Range(0, 10)) = 2.0
        _FluorescentPower("荧光幂次", Range(0.1, 5)) = 1.0
        
        // 边缘发光
        [Header(边缘发光)]
        _RimColor("边缘光颜色", Color) = (0.5,0.8,1,1)
        _RimPower("边缘光强度", Range(0, 10)) = 3.0
        _RimOffset("边缘偏移", Range(0, 1)) = 0.1
        
        // 动态效果
        [Header(动态效果)]
        _PulseSpeed("脉动速度", Range(0, 5)) = 1.0
        _PulseAmplitude("脉动幅度", Range(0, 1)) = 0.2
        _NoiseScale("噪波尺度", Range(0.1, 10)) = 1.0
        _NoiseSpeed("噪波速度", Range(0, 2)) = 0.5
        
        // 表面属性
        [Header(表面属性)]
        _Metallic("金属度", Range(0,1)) = 0.0
        _Smoothness("光滑度", Range(0,1)) = 0.5
        _NormalMap("法线贴图", 2D) = "bump" {}
        _NormalScale("法线强度", Range(0,2)) = 1.0
        
        // 自发光
        [Header(自发光)]
        _EmissionMap("自发光贴图", 2D) = "white" {}
        [HDR] _EmissionColor("自发光颜色", Color) = (0,0,0,1)
        
        // 高级设置
        [Header(高级设置)]
        [Toggle(_ALPHATEST_ON)] _AlphaTest("Alpha Test", Float) = 0.0
        _Cutoff("Alpha Cutoff", Range(0.0, 1.0)) = 0.5
        [Toggle(_SURFACE_TYPE_TRANSPARENT)] _Surface("透明表面", Float) = 0.0
    }
    
    SubShader
    {
        Tags 
        { 
            "RenderType" = "Opaque" 
            "RenderPipeline" = "UniversalPipeline"
            "IgnoreProjector" = "True"
        }
        LOD 300
        
        // ------------------------------------------------------------------
        // 前向渲染通道
        // ------------------------------------------------------------------
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            
            HLSLPROGRAM
            #pragma prefer_hlslcc gles
            #pragma exclude_renderers d3d11_9x
            #pragma target 3.0
            
            // -------------------------------------
            // 材质关键字
            // -------------------------------------
            #pragma shader_feature _NORMALMAP
            #pragma shader_feature _ALPHATEST_ON
            #pragma shader_feature _ALPHAPREMULTIPLY_ON
            #pragma shader_feature _EMISSION
            #pragma shader_feature _METALLICSPECGLOSSMAP
            #pragma shader_feature _SMOOTHNESS_TEXTURE_ALBEDO_CHANNEL_A
            #pragma shader_feature _OCCLUSIONMAP
            
            // -------------------------------------
            // URP关键字
            // -------------------------------------
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _MIXED_LIGHTING_SUBTRACTIVE
            
            // -------------------------------------
            // 渲染管线设置
            // -------------------------------------
            #pragma multi_compile_fog
            #pragma multi_compile_instancing
            
            // -------------------------------------
            // 顶点和片段着色器
            // -------------------------------------
            #pragma vertex LitPassVertex
            #pragma fragment LitPassFragment
            
            // -------------------------------------
            // 包含URP核心库
            // -------------------------------------
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            
            // -------------------------------------
            // 材质属性定义
            // -------------------------------------
            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
                float4 tangentOS    : TANGENT;
                float2 uv           : TEXCOORD0;
                float2 uv2          : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            
            struct Varyings
            {
                float2 uv                       : TEXCOORD0;
                float3 positionWS               : TEXCOORD1;
                float3 normalWS                 : TEXCOORD2;
                float4 tangentWS                : TEXCOORD3;
                float3 viewDirWS                : TEXCOORD4;
                float4 shadowCoord              : TEXCOORD5;
                float4 fogFactorAndVertexLight  : TEXCOORD6;
                float4 positionCS               : SV_POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            
            // -------------------------------------
            // 材质属性
            // -------------------------------------
            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);
            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);
            TEXTURE2D(_EmissionMap);
            SAMPLER(sampler_EmissionMap);
            
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _FluorescentColor;
                float4 _RimColor;
                float4 _EmissionColor;
                float _Metallic;
                float _Smoothness;
                float _FluorescentIntensity;
                float _FluorescentPower;
                float _RimPower;
                float _RimOffset;
                float _PulseSpeed;
                float _PulseAmplitude;
                float _NoiseScale;
                float _NoiseSpeed;
                float _NormalScale;
                float _Cutoff;
            CBUFFER_END
            
            // -------------------------------------
            // 噪波函数
            // -------------------------------------
            float noise(float2 uv)
            {
                return frac(sin(dot(uv, float2(12.9898, 78.233))) * 43758.5453);
            }
            
            float simpleNoise(float2 uv)
            {
                float2 i = floor(uv);
                float2 f = frac(uv);
                
                float a = noise(i);
                float b = noise(i + float2(1.0, 0.0));
                float c = noise(i + float2(0.0, 1.0));
                float d = noise(i + float2(1.0, 1.0));
                
                float2 u = f * f * (3.0 - 2.0 * f);
                
                return lerp(a, b, u.x) + 
                      (c - a) * u.y * (1.0 - u.x) + 
                      (d - b) * u.x * u.y;
            }
            
            // -------------------------------------
            // 顶点着色器
            // -------------------------------------
            Varyings LitPassVertex(Attributes input)
            {
                Varyings output = (Varyings)0;
                
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                
                VertexPositionInputs vertexInput = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normalInput = GetVertexNormalInputs(input.normalOS, input.tangentOS);
                
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                output.positionWS = vertexInput.positionWS;
                output.normalWS = normalInput.normalWS;
                output.viewDirWS = GetCameraPositionWS() - vertexInput.positionWS;
                output.positionCS = vertexInput.positionCS;
                
                // 计算阴影坐标
                output.shadowCoord = GetShadowCoord(vertexInput);
                
                // 计算雾效和顶点光照
                output.fogFactorAndVertexLight.x = ComputeFogFactor(vertexInput.positionCS.z);
                output.fogFactorAndVertexLight.yzw = VertexLighting(vertexInput.positionWS, normalInput.normalWS);
                
                return output;
            }
            
            // -------------------------------------
            // 片段着色器
            // -------------------------------------
            half4 LitPassFragment(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                
                // 采样基础贴图
                half4 baseColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                baseColor *= _BaseColor;
                
                // Alpha测试
                #ifdef _ALPHATEST_ON
                    clip(baseColor.a - _Cutoff);
                #endif
                
                // 计算法线
                half3 normalWS = normalize(input.normalWS);
                #ifdef _NORMALMAP
                    half4 normalSample = SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, input.uv);
                    half3 tangentNormal = UnpackNormalScale(normalSample, _NormalScale);
                    normalWS = TransformTangentToWorld(tangentNormal, half3x3(input.tangentWS.xyz, 
                        cross(input.normalWS, input.tangentWS.xyz) * input.tangentWS.w, input.normalWS));
                #endif
                
                // 计算视图方向
                half3 viewDirWS = normalize(input.viewDirWS);
                
                // 计算边缘光（菲涅尔效应）
                half rim = 1.0 - saturate(dot(viewDirWS, normalWS));
                rim = pow(rim, _RimPower);
                rim = smoothstep(_RimOffset, 1.0, rim);
                
                // 动态脉动效果
                half pulse = 1.0 + _PulseAmplitude * sin(_Time.y * _PulseSpeed);
                
                // 动态噪波效果
                half noiseValue = simpleNoise(input.positionWS.xz * _NoiseScale + _Time.y * _NoiseSpeed);
                half noiseInfluence = 0.5 + 0.5 * noiseValue;
                
                // 荧光颜色计算
                half3 fluorescent = _FluorescentColor.rgb;
                fluorescent *= _FluorescentIntensity;
                fluorescent = pow(fluorescent, _FluorescentPower);
                
                // 自发光贴图
                half4 emissionTex = SAMPLE_TEXTURE2D(_EmissionMap, sampler_EmissionMap, input.uv);
                
                // 最终自发光计算
                half3 finalEmission = fluorescent * pulse * noiseInfluence;
                finalEmission += _RimColor.rgb * rim * _RimPower;
                finalEmission *= emissionTex.rgb * _EmissionColor.rgb;
                
                // URP光照计算
                InputData inputData = (InputData)0;
                inputData.positionWS = input.positionWS;
                inputData.normalWS = normalWS;
                inputData.viewDirectionWS = viewDirWS;
                inputData.shadowCoord = input.shadowCoord;
                inputData.fogCoord = input.fogFactorAndVertexLight.x;
                inputData.vertexLighting = input.fogFactorAndVertexLight.yzw;
                inputData.bakedGI = SampleSH(normalWS);
                
                SurfaceData surfaceData = (SurfaceData)0;
                surfaceData.albedo = baseColor.rgb;
                surfaceData.alpha = baseColor.a;
                surfaceData.metallic = _Metallic;
                surfaceData.smoothness = _Smoothness;
                surfaceData.emission = finalEmission;
                surfaceData.occlusion = 1.0;
                surfaceData.normalTS = normalWS;
                
                // 应用URP光照
                half4 color = UniversalFragmentPBR(inputData, surfaceData);
                
                // 应用雾效
                color.rgb = MixFog(color.rgb, inputData.fogCoord);
                
                return color;
            }
            ENDHLSL
        }
        
        // ------------------------------------------------------------------
        // 阴影投射通道
        // ------------------------------------------------------------------
        Pass
        {
            Name "ShadowCaster"
            Tags{"LightMode" = "ShadowCaster"}
            
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Back
            
            HLSLPROGRAM
            #pragma prefer_hlslcc gles
            #pragma target 3.0
            
            #pragma shader_feature _ALPHATEST_ON
            #pragma multi_compile_instancing
            
            #pragma vertex ShadowPassVertex
            #pragma fragment ShadowPassFragment
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
            
            float3 _LightDirection;
            
            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
                float2 uv           : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            
            struct Varyings
            {
                float2 uv           : TEXCOORD0;
                float4 positionCS   : SV_POSITION;
            };
            
            Varyings ShadowPassVertex(Attributes input)
            {
                Varyings output;
                UNITY_SETUP_INSTANCE_ID(input);
                
                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
                
                float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, _LightDirection));
                
                output.uv = input.uv;
                output.positionCS = positionCS;
                
                return output;
            }
            
            half4 ShadowPassFragment(Varyings input) : SV_TARGET
            {
                #ifdef _ALPHATEST_ON
                    half4 baseColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                    clip(baseColor.a - _Cutoff);
                #endif
                
                return 0;
            }
            ENDHLSL
        }
    }
    
    FallBack "Universal Render Pipeline/Lit"
    CustomEditor "UnityEditor.Rendering.Universal.ShaderGUI.LitShader"
}

// URP简化版荧光Shader（移动端优化）
Shader "Universal Render Pipeline/Custom/FluorescentSimple"
{
    Properties
    {
        [MainTexture] _BaseMap("基础贴图", 2D) = "white" {}
        [MainColor] _BaseColor("基础颜色", Color) = (1,1,1,1)
        [HDR] _FluorescentColor("荧光颜色", Color) = (0,1,0,1)
        _FluorescentIntensity("荧光强度", Range(0, 5)) = 2.0
    }
    
    SubShader
    {
        Tags 
        { 
            "RenderType" = "Opaque" 
            "RenderPipeline" = "UniversalPipeline"
        }
        LOD 100
        
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            
            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
            };
            
            struct Varyings
            {
                float2 uv : TEXCOORD0;
                float fogCoord : TEXCOORD1;
                float4 positionCS : SV_POSITION;
            };
            
            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);
            
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _FluorescentColor;
                float _FluorescentIntensity;
            CBUFFER_END
            
            Varyings vert(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                output.fogCoord = ComputeFogFactor(output.positionCS.z);
                return output;
            }
            
            half4 frag(Varyings input) : SV_Target
            {
                half4 baseColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv) * _BaseColor;
                half3 emission = _FluorescentColor.rgb * _FluorescentIntensity;
                baseColor.rgb += emission;
                baseColor.rgb = MixFog(baseColor.rgb, input.fogCoord);
                return baseColor;
            }
            ENDHLSL
        }
    }
}