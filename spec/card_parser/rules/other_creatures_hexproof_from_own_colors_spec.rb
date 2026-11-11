# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Each other creature you control has hexproof from each of its colors.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Tamlike {1}{G}\nCreature — Gorgon\nEach other creature you control has hexproof from each of its colors.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTamlike)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:tam) { ResolvePermanent("Parsed Tamlike", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:enemy_bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives another creature hexproof from its own color only" do
    expect(bears.hexproof_from?(:green)).to be(true)
    expect(bears.hexproof_from?(:red)).to be(false)
  end

  it "does not give itself hexproof" do
    expect(tam.hexproof_from?(:green)).to be(false)
  end

  it "does not affect an opponent's creatures" do
    expect(enemy_bears.hexproof_from?(:green)).to be(false)
  end

  it "stops an opposing source of that color from targeting" do
    expect(bears.can_be_targeted_by?(enemy_bears, controller: p2)).to be(false)
  end

  it "lets an opposing source of another color target" do
    expect(bears.can_be_targeted_by?(Card("Shock", owner: p2), controller: p2)).to be(true)
  end
end
