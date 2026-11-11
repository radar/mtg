# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Activate only if there is an Elf card in your graveyard.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Dignitary {1}{G}\nCreature — Elf\n{T}: Add {G}{G}. Activate only if there is an Elf card in your graveyard.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDignitary)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:dignitary) { ResolvePermanent("Parsed Dignitary", owner: p1) }

  def ability = dignitary.activated_abilities.first

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reads the condition into requirements_met?" do
    expect(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      .to include('requirements_met? = super && (controller.graveyard.by_type("Elf").any?)')
  end

  it "can't be activated with no Elf card in the graveyard" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))

    expect(ability.requirements_met?).to be(false)
  end

  it "can be activated with an Elf card in the graveyard" do
    p1.graveyard.add(Card("Llanowar Elves", owner: p1))

    expect(ability.requirements_met?).to be(true)
  end
end
