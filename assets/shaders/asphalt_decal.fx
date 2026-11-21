texture gTexture;

sampler2D TexSampler = sampler_state
{
    Texture = <gTexture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MinFilter = Linear;
    MagFilter = Linear;
};

float4 AsphaltDecalPS(float2 texCoord : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    return tex2D(TexSampler, texCoord) * diffuse;
}

technique AsphaltDecalTechnique
{
    pass P0
    {
        AlphaBlendEnable = TRUE;
        SrcBlend = SRCALPHA;
        DestBlend = INVSRCALPHA;
        ZEnable = TRUE;
        ZWriteEnable = FALSE;
        DepthBias = -0.000008;
        CullMode = NONE;
        PixelShader = compile ps_2_0 AsphaltDecalPS();
    }
}
