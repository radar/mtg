# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"You may have ~ enter as a copy of any creature on the battlefield, except it has changeling.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Shape Mimic {3}{U}{U}\nCreature — Shapeshifter\nChangeling\nConvoke\n" \
      "You may have ~ enter as a copy of any creature on the battlefield, except it has changeling.\n0/0\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShapeMimic)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:target) { ResolvePermanent("Shinestriker", owner: p2) } # 3/3 flying Elemental

  def enter_as_copy_of(creature)
    mimic = ResolvePermanent("Parsed Shape Mimic", owner: p1)
    game.resolve_choice!
    game.resolve_choice!(target: creature)
    game.tick!
    mimic
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "may enter as a copy of any creature on the battlefield" do
    mimic = enter_as_copy_of(target)

    expect(mimic.name).to eq("Shinestriker")
    expect([mimic.power, mimic.toughness]).to eq([3, 3])
    expect(mimic).to be_flying
  end

  it "is every creature type" do
    mimic = enter_as_copy_of(target)

    expect(mimic.type?("Elf")).to be(true)
    expect(mimic.type?("Goblin")).to be(true)
  end

  it "dies as a 0/0 when you decline" do
    mimic = ResolvePermanent("Parsed Shape Mimic", owner: p1)
    game.skip_choice!
    game.settle!

    expect(game.battlefield.permanents).not_to include(mimic)
  end
end
