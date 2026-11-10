# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Activated abilities of sources with the chosen name can't be activated unless they're mana abilities." do
  include_context "two player game"

  let(:text) do
    "Parsed Locker {2}\nArtifact\nAs ~ enters, choose a card name.\n" \
      "Activated abilities of sources with the chosen name can't be activated unless they're mana abilities.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLocker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:locker) { ResolvePermanent("Parsed Locker", owner: p1) }
  let!(:archive) { ResolvePermanent("Hedron Archive", owner: p1) }

  def choose!(name)
    game.settle!
    game.resolve_choice!(choice: name)
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "stops non-mana abilities of sources with the chosen name" do
    choose!("Hedron Archive")
    p1.add_mana(red: 2)

    expect do
      p1.activate_ability(ability: archive.activated_abilities.last) { |a| a.pay_mana(generic: { red: 2 }) }
    end.to raise_error(Magic::IllegalAction, /can't be activated/)
  end

  it "still allows mana abilities" do
    choose!("Hedron Archive")
    p1.activate_ability(ability: archive.activated_abilities.first)

    expect(archive).to be_tapped
  end

  it "does not stop sources with another name" do
    choose!("Lightning Bolt")
    p1.add_mana(red: 2)
    p1.activate_ability(ability: archive.activated_abilities.last) { |a| a.pay_mana(generic: { red: 2 }) }
    game.stack.resolve!
    game.settle!

    expect(p1.graveyard.cards).to include(archive.card)
  end
end
