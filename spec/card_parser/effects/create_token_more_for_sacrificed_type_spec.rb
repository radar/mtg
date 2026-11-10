# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Sacrifice another creature: Create a Blood token. If you sacrificed an Angel this way, create a number of Blood tokens equal to its toughness instead." do
  include_context "two player game"

  let(:text) do
    "Parsed Blood Altar {B}\nArtifact\n" \
      "Sacrifice another creature: Create a Blood token. If you sacrificed an Angel this way, create a number of Blood tokens equal to its toughness instead.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBloodAltar)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:altar) { ResolvePermanent("Parsed Blood Altar", owner: p1) }

  def sacrifice(creature)
    p1.activate_ability(ability: altar.activated_abilities.first) { _1.pay_sacrifice(creature) }
    game.stack.resolve!
    game.settle!
  end

  def bloods = p1.permanents.select { _1.name == "Blood" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates one Blood token for a non-Angel" do
    sacrifice(ResolvePermanent("Grizzly Bears", owner: p1))

    expect(bloods.size).to eq(1)
  end

  it "creates Blood tokens equal to an Angel's toughness" do
    sacrifice(ResolvePermanent("Archway Angel", owner: p1))

    expect(bloods.size).to eq(4)
  end
end
