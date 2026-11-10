# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{T}: Return another target permanent you control and all Auras you control attached to it to their owner's hand. Activate only during your turn." do
  include_context "two player game"

  let(:text) do
    "Parsed Returner {2}{W}\nArtifact\n" \
      "{T}: Return another target permanent you control and all Auras you control attached to it to their owner's hand. Activate only during your turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedReturner)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:returner) { ResolvePermanent("Parsed Returner", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:ability) { returner.activated_abilities.first }

  def activate(target)
    p1.activate_ability(ability: ability) { _1.targeting(target) }
    game.stack.resolve!
    game.settle!
  end

  def enchant(creature, player)
    aura = Card("Ethereal Armor", owner: player)
    player.hand.add(aura)
    player.add_mana(white: 1)
    player.cast(card: aura) do |action|
      action.targeting(creature)
      action.pay_mana(white: 1)
    end
    game.stack.resolve!
    game.settle!
    aura
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns the target and Auras you control attached to it" do
    aura = enchant(bear, p1)

    activate(bear)

    expect(aura.zone).to eq(p1.hand)
    expect(bear.card.zone).to eq(p1.hand)
  end

  it "can't target itself" do
    expect(ability.target_choices).not_to include(returner)
    expect(ability.target_choices).to include(bear)
  end

  it "can only be activated during your turn" do
    go_to_main_phase_for!(p2)

    expect { p1.activate_ability(ability: ability) { _1.targeting(bear) } }.to raise_error(Magic::IllegalAction)
  end
end
